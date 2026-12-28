#!/usr/bin/env python3
"""Las cuentas del guion del capítulo 18 (no es código del capítulo: lo usa
ejecutar.sh). Lee lo que guardó registro.py (registro.jsonl), lo que
devolvió catalogo a curl y lo que publicó /actuator/metrics, y escribe
tablas con coma decimal. No llama a nada.

Cada tramo es «desde:hasta», en líneas de registro.jsonl (contadas desde 1).

  gasto <registro> <tramo>
      Por modelo pedido, las peticiones POST, sus códigos HTTP, los tokens
      y la suma de usage.cost (también de las respuestas por partes, cuyo
      usage llega en la última parte).
  vistas <registro> <tramo>
      Una línea por petición: ruta, modelo, código, duración (y la primera
      parte, si es por partes), qué es, por el principio de su mensaje, y
      los tokens.
  herramientas <carpeta> <casos.json>
      De cada caso de la familia herramientas, lo que devolvió POST
      /asistente/peticiones (<carpeta>/<id>.json y <id>.medida): código,
      tiempo, categorías del enrutado, herramientas pedidas, si está la
      esperada y la cuenta de CuentaAdvisor.
  cotejo <registro> <tramo> <carpeta> <salidas> <marca> <entrada.json> <salida.json>
      Los tokens de chat de la familia, de cuatro fuentes: la métrica
      gen_ai.client.token.usage, la suma de las cuentas de CuentaAdvisor,
      la del registro de salidas (los ficheros de <salidas> escritos desde
      <marca>, en milisegundos) y la de registro.py.
  coste <registro> <tramo> <precio.json> <modelo>
      Los tokens de las peticiones del tramo a <modelo> por el precio del
      modelo de pago
      (<precio.json>, lo que da /api/v1/models de su id), y lo que costaron
      de verdad las peticiones de embeddings del tramo.
  tiempos <registro> <tramo> <carpeta de métricas>
      La tabla de tiempos por pieza de una conversación con RAG y memoria.
  ultima-parte <registro>
      De la última petición por partes: cuántas partes trajeron
      razonamiento y cuántas texto, cuándo llegó la primera con texto, y la
      última parte con su usage.
  vista <registro> <tramo con 20 eventos> <tramo con 2>
      Los tokens de entrada de cada turno de las dos conversaciones.
  topk <registro> <tramo con 4> <tramo con 2> <carpeta 4> <carpeta 2> <casos.json>
      De cada pregunta, los tokens de entrada y si la respuesta cita el
      documento y la sección esperados.
  enrutado <registro> <tramo del modelo de chat> <tramo del segundo> <carpeta> <carpeta> <casos.json>
      De cada petición, la llamada de enrutado (tokens, duración, 429) y
      lo que acertó con cada modelo.
"""
import json
import pathlib
import sys
from collections import Counter


def coma(x, decimales=1):
    return f"{x:.{decimales}f}".replace(".", ",")


def miles(n):
    return f"{n:,}".replace(",", ".")


def lineas(registro, tramo):
    desde, hasta = (int(x) for x in tramo.split(":"))
    todas = open(registro, encoding="utf-8").read().splitlines()
    return [json.loads(l) for l in todas[desde - 1:hasta]] if hasta >= desde else []


def uso(r):
    """El usage de la respuesta; en una por partes, el de la parte que lo
    trae (la última con datos)."""
    texto = r.get("respuesta") or ""
    try:
        return json.loads(texto).get("usage") or {}
    except ValueError:
        pass
    encontrado = {}
    for l in texto.splitlines():
        if l.startswith("data:") and "usage" in l:
            try:
                encontrado = json.loads(l[5:]).get("usage") or encontrado
            except ValueError:
                pass
    return encontrado


def que_es(r):
    p = r.get("peticion") or {}
    if "input" in p:
        n = len(p["input"]) if isinstance(p["input"], list) else 1
        return f"embeddings de {n} texto{'s' if n != 1 else ''}"
    mensajes = p.get("messages") or []
    sistema = next((m.get("content") or "" for m in mensajes
                    if m.get("role") == "system"), "")
    usuario = next((m.get("content") or "" for m in reversed(mensajes)
                    if m.get("role") == "user"), "")
    if isinstance(usuario, list):
        usuario = " ".join(c.get("text", "") for c in usuario)
    if sistema.startswith("Repartes una petición"):
        return "enrutado"
    if usuario.startswith("Reescribe el último mensaje"):
        return "reescritura"
    if usuario.startswith("Responde a la pregunta solo con los fragmentos"):
        return "respuesta con fragmentos"
    if usuario.startswith("Ningún fragmento"):
        return "respuesta sin fragmentos"
    if p.get("tools"):
        vuelta = sum(1 for m in mensajes if m.get("role") == "tool")
        return f"herramientas, vuelta con {vuelta} resultado{'s' if vuelta != 1 else ''}"
    return "«" + usuario.split("\n")[0][:40] + "…»"


def chat(r):
    return r["metodo"] == "POST" and r["ruta"].endswith("/chat/completions")


def gasto(registro, tramo):
    modelos = {}
    for r in lineas(registro, tramo):
        if r["metodo"] != "POST":
            continue
        m = modelos.setdefault(r["peticion"]["model"], [0, 0, 0, 0.0, Counter()])
        u = uso(r)
        m[0] += 1
        m[4][r["codigo"]] += 1
        m[1] += u.get("prompt_tokens") or 0
        m[2] += u.get("completion_tokens") or 0
        m[3] += u.get("cost") or 0
    if not modelos:
        print("Ninguna petición POST.")
    for modelo, (n, entrada, salida, coste, codigos) in modelos.items():
        http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(codigos.items()))
        peticiones = "petición" if n == 1 else "peticiones"
        dolares = f"{coste:.10f}".rstrip("0").rstrip(".")
        print(f"{modelo}: {n} {peticiones} ({http}); tokens: {entrada} de "
              f"entrada, {salida} de salida; usage.cost sumado: {dolares}")


def vistas(registro, tramo):
    for r in lineas(registro, tramo):
        if r["metodo"] != "POST":
            print(f"{r['metodo']} {r['ruta']}, HTTP {r['codigo']}")
            continue
        u = uso(r)
        partes = ""
        if r.get("por_partes"):
            primera = r.get("ms_primera_parte")
            partes = (", por partes, la primera con texto a "
                      + (coma(primera / 1000) + " s" if primera is not None else "ninguna"))
        razonamiento = (u.get("completion_tokens_details") or {}).get("reasoning_tokens")
        tokens = f"{u.get('prompt_tokens', 0)} de entrada"
        if chat(r):
            tokens += f", {u.get('completion_tokens', 0)} de salida ({razonamiento or 0} de razonamiento)"
        error = ""
        if r["codigo"] != 200:
            try:
                error = " · " + json.loads(r["respuesta"])["error"]["message"][:80]
            except (ValueError, KeyError, TypeError):
                error = ""
        print(f"POST {r['ruta'].removeprefix('/api/v1')} · {r['peticion']['model']} · "
              f"HTTP {r['codigo']} en {coma(r['ms'] / 1000)} s{partes} · "
              f"{que_es(r)} · tokens: {tokens}{error}")


def resultado_herramientas(carpeta, caso):
    cuerpo = pathlib.Path(carpeta, caso["id"] + ".json")
    fichero = pathlib.Path(carpeta, caso["id"] + ".medida")
    medida = fichero.read_text().split() if fichero.exists() else ["-", "0"]
    try:
        respuesta = json.loads(cuerpo.read_text(encoding="utf-8"))
    except (ValueError, OSError):
        respuesta = {}
    partes = respuesta.get("partes") or []
    categorias = [p.get("categoria") for p in partes]
    pedidas = []
    for p in partes:
        resultado = p.get("resultado")
        if isinstance(resultado, dict):
            pedidas += [l.get("herramienta") for l in resultado.get("llamadas") or []]
    return {"http": medida[0], "segundos": float(medida[1]),
            "categorias": categorias, "pedidas": pedidas,
            "acierta": categorias == ["consulta"] and caso["herramienta"] in pedidas,
            "coste": respuesta.get("coste") or {}}


def herramientas(carpeta, casos):
    lista = json.load(open(casos, encoding="utf-8"))["herramientas"]
    aciertos = 0
    total = {"llamadas": 0, "tokensEntrada": 0, "tokensSalida": 0}
    print(f"{'caso':<15} {'HTTP':<4} {'tiempo':>7}  {'enrutado':<9} {'acierta':<8} CuentaAdvisor")
    for caso in lista:
        r = resultado_herramientas(carpeta, caso)
        aciertos += r["acierta"]
        for k in total:
            total[k] += r["coste"].get(k) or 0
        c = r["coste"]
        print(f"{caso['id']:<15} {r['http']:<4} {coma(r['segundos']):>5} s  "
              f"{','.join(map(str, r['categorias'])) or '-':<9} "
              f"{'sí' if r['acierta'] else 'no':<8} "
              f"{c.get('llamadas', 0)} llamadas, {c.get('tokensEntrada', 0)} + {c.get('tokensSalida', 0)} tokens")
        print(f"{'':<16}pedidas: {', '.join(map(str, r['pedidas'])) or 'ninguna'} "
              f"(esperada: {caso['herramienta']})")
    print("Aciertan (enrutado a consulta y la herramienta esperada entre las")
    print(f"pedidas): {aciertos} de {len(lista)}")
    print(f"CuentaAdvisor, sumado: {total['llamadas']} llamadas, "
          f"{total['tokensEntrada']} tokens de entrada y {total['tokensSalida']} de salida")


def cotejo(registro, tramo, carpeta, salidas, marca, entrada, salida):
    metrica = [json.load(open(f))["measurements"][0]["value"] for f in (entrada, salida)]
    cuentas = [0, 0, 0]
    for f in pathlib.Path(carpeta).glob("*.json"):
        try:
            c = json.loads(f.read_text(encoding="utf-8")).get("coste") or {}
        except ValueError:
            c = {}
        cuentas[0] += c.get("llamadas") or 0
        cuentas[1] += c.get("tokensEntrada") or 0
        cuentas[2] += c.get("tokensSalida") or 0
    guardadas = [0, 0, 0]
    for f in pathlib.Path(salidas).rglob("*.json"):
        if f.stat().st_mtime * 1000 >= int(marca):
            s = json.loads(f.read_text(encoding="utf-8"))
            guardadas[0] += 1
            guardadas[1] += s.get("tokensEntrada") or 0
            guardadas[2] += s.get("tokensSalida") or 0
    vistos = [0, 0, 0]
    for r in lineas(registro, tramo):
        if chat(r) and r["codigo"] == 200:
            u = uso(r)
            vistos[0] += 1
            vistos[1] += u.get("prompt_tokens") or 0
            vistos[2] += u.get("completion_tokens") or 0
    print("fuente                                          llamadas  entrada   salida")
    print(f"{'gen_ai.client.token.usage (chat)':<47} {'-':>8} {int(metrica[0]):>8} {int(metrica[1]):>8}")
    print(f"{'CuentaAdvisor, sumada':<47} {cuentas[0]:>8} {cuentas[1]:>8} {cuentas[2]:>8}")
    print(f"{'RegistroSalidasAdvisor, ficheros del paso':<47} {guardadas[0]:>8} {guardadas[1]:>8} {guardadas[2]:>8}")
    print(f"{'registro.py, usage de cada respuesta 200':<47} {vistos[0]:>8} {vistos[1]:>8} {vistos[2]:>8}")


def coste(registro, tramo, precio, modelo):
    p = json.load(open(precio))
    entrada = salida = 0
    embeddings = 0.0
    n_embeddings = tokens_embeddings = 0
    for r in lineas(registro, tramo):
        if r["metodo"] != "POST" or r["codigo"] != 200:
            continue
        u = uso(r)
        if chat(r):
            if r["peticion"]["model"] != modelo:
                continue
            entrada += u.get("prompt_tokens") or 0
            salida += u.get("completion_tokens") or 0
        else:
            n_embeddings += 1
            tokens_embeddings += u.get("prompt_tokens") or 0
            embeddings += u.get("cost") or 0
    pe, ps = float(p["pricing"]["prompt"]), float(p["pricing"]["completion"])
    print(f"Precio de {p['id']} ({p['canonical_slug']}):")
    print(f"  {coma(pe * 1e6, 2)} $ por millón de tokens de entrada y "
          f"{coma(ps * 1e6, 2)} $ por millón de salida")
    print(f"Tokens de las peticiones a {modelo}:")
    print(f"  {miles(entrada)} de entrada y {miles(salida)} de salida")
    print("Coste estimado:")
    print(f"  {miles(entrada)} × {coma(pe * 1e6, 2)} / 1.000.000 + "
          f"{miles(salida)} × {coma(ps * 1e6, 2)} / 1.000.000 = "
          f"{coma(entrada * pe + salida * ps, 6)} $")
    print("Embeddings de estas peticiones, de verdad:")
    print(f"  {n_embeddings} peticiones, {tokens_embeddings} tokens, "
          f"usage.cost sumado {coma(embeddings, 8)} $")


def medida(carpeta, clave):
    f = pathlib.Path(carpeta, clave + ".json")
    if not f.exists():
        return 0, 0.0
    m = {x["statistic"]: x["value"] for x in json.load(open(f)).get("measurements", [])}
    return int(m.get("COUNT", 0)), m.get("TOTAL_TIME", 0.0)


def tiempos(registro, tramo, carpeta):
    http = medida(carpeta, "http")
    cliente = medida(carpeta, "cliente")
    chat_m = medida(carpeta, "chat")
    emb = medida(carpeta, "embedding")
    busq = medida(carpeta, "busqueda")
    turnos = http[0] or 1
    por_tipo = {}
    for r in lineas(registro, tramo):
        if r["metodo"] == "POST":
            t = por_tipo.setdefault(que_es(r).split(",")[0], [0, 0])
            t[0] += 1
            t[1] += r["ms"] / 1000
    # La observación query del almacén lleva dentro el embedding de la
    # pregunta: la fila de pgvector es la diferencia, y las cuatro de abajo
    # más «lo demás» suman la petición entera.
    filas = [
        ("Petición HTTP entera", http),
        ("Modelo de chat (gen_ai.client.operation)", chat_m),
        ("Embedding de la pregunta (ídem)", emb),
        ("Búsqueda en pgvector, sin el embedding", (busq[0], busq[1] - emb[1])),
    ]
    print(f"{turnos} turnos; segundos sumados y por turno, y parte de la petición entera")
    print(f"{'pieza':<42} {'veces':>5} {'total':>7} {'turno':>6} {'parte':>7}")
    for nombre, (n, total) in filas:
        parte = total / http[1] * 100 if http[1] else 0
        print(f"{nombre:<42} {n:>5} {coma(total):>7} {coma(total / turnos):>6} {coma(parte, 0):>5} %")
    resto = http[1] - chat_m[1] - busq[1]
    print(f"{'Lo demás: memoria, plantillas, advisors…':<42} {'':>5} "
          f"{coma(resto):>7} {coma(resto / turnos):>6} {coma(resto / http[1] * 100 if http[1] else 0, 0):>5} %")
    print(f"La búsqueda entera (db.vector.client.operation, query), {coma(busq[1])} s,")
    print("lleva dentro el embedding de la pregunta.")
    print(f"spring.ai.chat.client: {cliente[0]} llamadas del cliente de chat, "
          f"{coma(cliente[1])} s, más que la")
    print("petición entera: la de la reescritura va dentro de la de la respuesta,")
    print("y su tiempo se cuenta dos veces.")
    print()
    print("Lo que vio registro.py, por tipo de petición (duración en el proveedor):")
    for tipo, (n, s) in por_tipo.items():
        print(f"  {tipo:<30} {n:>3} peticiones, {coma(s)} s, {coma(s / n)} s de media")


def ultima_parte(registro):
    todas = [json.loads(l) for l in open(registro, encoding="utf-8")]
    r = next(x for x in reversed(todas) if x.get("por_partes"))
    datos = [l[5:].strip() for l in r["respuesta"].splitlines() if l.startswith("data:")]
    trozos = []
    for d in datos:
        try:
            trozos.append(json.loads(d))
        except ValueError:
            pass
    con_razonamiento = sum(1 for t in trozos for c in t.get("choices") or []
                           if (c.get("delta") or {}).get("reasoning"))
    con_texto = sum(1 for t in trozos for c in t.get("choices") or []
                    if (c.get("delta") or {}).get("content"))
    print(f"Petición por partes de las {r['inicio']}:")
    print(f"  HTTP {r['codigo']}, {coma(r['ms'] / 1000)} s en el proveedor")
    print(f"Líneas data: {len(datos)} ({len(trozos)} con JSON y {len(datos) - len(trozos)} sin él: {datos[-1]})")
    print(f"Partes con razonamiento (delta.reasoning): {con_razonamiento}; con texto (delta.content): {con_texto}")
    primera = r.get("ms_primera_parte")
    print("Primera parte con texto a " + (coma(primera / 1000) + " s" if primera is not None else "ninguna"))
    ultima = next(t for t in reversed(trozos) if t.get("usage"))
    c = ultima["choices"][0] if ultima.get("choices") else {}
    print(f"La parte con usage: finish_reason {c.get('finish_reason')},")
    print(f"  delta {json.dumps(c.get('delta'), ensure_ascii=False)}")
    u = ultima["usage"]
    print(f"  usage: prompt_tokens {u.get('prompt_tokens')}, completion_tokens "
          f"{u.get('completion_tokens')}")
    print(f"  ({(u.get('completion_tokens_details') or {}).get('reasoning_tokens')} "
          f"de razonamiento), total_tokens {u.get('total_tokens')}, cost {u.get('cost')}")


def turnos(registro, tramo):
    """Por cada turno (una reescritura y una respuesta), sus tokens."""
    salida, actual = [], {}
    for r in lineas(registro, tramo):
        if not chat(r):
            continue
        tipo = que_es(r)
        u = uso(r)
        if tipo == "reescritura":
            actual = {"reescritura": u.get("prompt_tokens") or 0}
        elif tipo.startswith("respuesta"):
            actual["respuesta"] = u.get("prompt_tokens") or 0
            actual["mensajes"] = len(r["peticion"]["messages"])
            salida.append(actual)
            actual = {}
    return salida


def vista(registro, tramo_a, tramo_b):
    a, b = turnos(registro, tramo_a), turnos(registro, tramo_b)
    print("Tokens de entrada de cada turno (reescritura + respuesta) y mensajes de")
    print("la respuesta")
    print("turno   vista de 20 eventos              vista de 2 eventos")
    suma_a = suma_b = 0
    for i in range(max(len(a), len(b))):
        def celda(t):
            if not t:
                return "-"
            return f"{t['reescritura']} + {t['respuesta']} = {t['reescritura'] + t['respuesta']} ({t['mensajes']} mensajes)"
        ta = a[i] if i < len(a) else None
        tb = b[i] if i < len(b) else None
        suma_a += (ta["reescritura"] + ta["respuesta"]) if ta else 0
        suma_b += (tb["reescritura"] + tb["respuesta"]) if tb else 0
        print(f"{i + 1:<7} {celda(ta):<32} {celda(tb)}")
    print(f"Suma: {miles(suma_a)} con 20 eventos y {miles(suma_b)} con 2 "
          f"({coma((1 - suma_b / suma_a) * 100 if suma_a else 0, 0)} % menos)")


def respuestas_doc(carpeta, casos):
    lista = json.load(open(casos, encoding="utf-8"))["preguntas"]
    filas = []
    for caso in lista:
        f = pathlib.Path(carpeta, caso["id"] + ".json")
        if not f.exists():
            continue
        try:
            r = json.loads(f.read_text(encoding="utf-8"))
        except ValueError:
            r = {}
        citas = [(c.get("fuente"), c.get("seccion")) for c in r.get("citas") or []]
        filas.append((caso["id"], (caso["documento"], caso["seccion"]) in citas))
    return filas


def topk(registro, tramo_a, tramo_b, carpeta_a, carpeta_b, casos):
    def entradas(tramo):
        return [uso(r).get("prompt_tokens") or 0 for r in lineas(registro, tramo)
                if chat(r) and r["codigo"] == 200]
    ea, eb = entradas(tramo_a), entradas(tramo_b)
    ra, rb = respuestas_doc(carpeta_a, casos), respuestas_doc(carpeta_b, casos)
    print("pregunta     topK 4: entrada, cita esperada    topK 2: entrada, cita esperada")
    for i, (id_, cita_a) in enumerate(ra):
        cita_b = rb[i][1] if i < len(rb) else None
        print(f"{id_:<12} {ea[i] if i < len(ea) else '-':>6}  {'sí' if cita_a else 'no':<22} "
              f"{eb[i] if i < len(eb) else '-':>6}  {'sí' if cita_b else 'no'}")
    print(f"Suma de tokens de entrada: {miles(sum(ea))} con topK 4 y {miles(sum(eb))} con topK 2 "
          f"({coma((1 - sum(eb) / sum(ea)) * 100 if ea and sum(ea) else 0, 0)} % menos)")
    print(f"Con la cita esperada: {sum(c for _, c in ra)} de {len(ra)} con topK 4 y "
          f"{sum(c for _, c in rb)} de {len(rb)} con topK 2")


def enrutado(registro, tramo_a, tramo_b, carpeta_a, carpeta_b, casos):
    lista = json.load(open(casos, encoding="utf-8"))["herramientas"]

    def llamadas(tramo):
        """Por caso (su petición en el mensaje del usuario), la llamada de
        enrutado con 200 y cuántas respuestas de error hubo antes."""
        salida, errores, modelo = {}, Counter(), "-"
        for r in lineas(registro, tramo):
            if not (chat(r) and que_es(r) == "enrutado"):
                continue
            modelo = r["peticion"]["model"]
            texto = json.dumps(r["peticion"]["messages"], ensure_ascii=False)
            caso = next((c["id"] for c in lista
                         if json.dumps(c["peticion"], ensure_ascii=False)[1:-1] in texto), None)
            if r["codigo"] != 200:
                errores[caso] += 1
                continue
            u = uso(r)
            salida[caso] = (u.get("prompt_tokens") or 0, u.get("completion_tokens") or 0,
                            (u.get("completion_tokens_details") or {}).get("reasoning_tokens") or 0,
                            r["ms"] / 1000)
        return salida, errores, modelo

    la, xa, modelo_a = llamadas(tramo_a)
    lb, xb, modelo_b = llamadas(tramo_b)
    print("Llamada de enrutado de cada petición: tokens de entrada / de salida")
    print("(de razonamiento) / duración, respuestas de error antes y si acierta")

    def celda(l, x, carpeta, caso):
        r = resultado_herramientas(carpeta, caso)
        veredicto = "acierta" if r["acierta"] else "falla"
        errores = f", {x[caso['id']]} con error" if x[caso["id"]] else ""
        if caso["id"] not in l:
            return f"sin enrutado con 200{errores} (HTTP {r['http']}), {veredicto}"
        e, s, z, t = l[caso["id"]]
        return f"{e} / {s} ({z}) / {coma(t)} s{errores}, {veredicto}"

    for nombre, l, x, carpeta in ((modelo_a, la, xa, carpeta_a), (modelo_b, lb, xb, carpeta_b)):
        print()
        print(nombre)
        for caso in lista:
            print(f"  {caso['id']:<15} {celda(l, x, carpeta, caso)}")
        aciertos = sum(resultado_herramientas(carpeta, c)["acierta"] for c in lista)
        if l:
            v = list(l.values())
            print(f"  {len(v)} enrutados con 200 y {sum(x.values())} respuestas de error; "
                  f"salida media {coma(sum(s for _, s, _, _ in v) / len(v), 0)} tokens,")
            print(f"  duración media {coma(sum(t for _, _, _, t in v) / len(v))} s; "
                  f"aciertan {aciertos} de {len(lista)}")


def main():
    orden, args = sys.argv[1], sys.argv[2:]
    {"gasto": gasto, "vistas": vistas, "herramientas": herramientas,
     "cotejo": cotejo, "coste": coste, "tiempos": tiempos,
     "ultima-parte": ultima_parte, "vista": vista, "topk": topk,
     "enrutado": enrutado}[orden](*args)


if __name__ == "__main__":
    main()
