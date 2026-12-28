#!/usr/bin/env python3
"""Las cuentas del guion del capítulo 19 (no es código del capítulo: lo usa
ejecutar.sh). Lee lo que guardó registro.py (registro.jsonl) y lo que
devolvió catalogo a curl, y escribe con coma decimal. No llama a nada.

Cada tramo es «desde:hasta», en líneas de registro.jsonl (contadas desde 1).

  gasto <registro> <tramo>
      Por modelo pedido, las peticiones POST, sus códigos HTTP, los tokens
      y la suma de usage.cost.
  vistas <registro> <tramo>
      Una línea por petición: ruta, modelo, código, duración, qué es, por
      el principio de su mensaje, y los tokens.
  comparar <carpeta de Compose> <carpeta de kind>
      La misma secuencia en los dos despliegues (filas del almacén, la
      pregunta con su cita, el alta y su confirmación, y los productos), lo
      que sale en cada uno y si coincide. Cada carpeta tiene filas.txt,
      pregunta.json, alta.json, confirmar.json y productos.json, con el
      código HTTP en <nombre>.codigo.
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


def leer(carpeta, nombre):
    ruta = pathlib.Path(carpeta, nombre)
    if not ruta.exists():
        return None
    texto = ruta.read_text(encoding="utf-8").strip()
    try:
        return json.loads(texto)
    except ValueError:
        return texto


def como(valor, tipo):
    """El valor si es del tipo; si no (un error en texto), uno vacío."""
    return valor if isinstance(valor, tipo) else tipo()


def resumen(carpeta):
    """Lo que se compara de un despliegue, en el orden de la secuencia."""
    filas = leer(carpeta, "filas.txt")
    pregunta = como(leer(carpeta, "pregunta.json"), dict)
    alta = como(leer(carpeta, "alta.json"), dict)
    confirmar = como(leer(carpeta, "confirmar.json"), dict)
    productos = como(leer(carpeta, "productos.json"), list)
    codigo = lambda n: leer(carpeta, n + ".codigo")
    citas = [f"{c.get('fuente')} § {c.get('seccion')}"
             for c in (pregunta.get("citas") or [])]
    partes = alta.get("partes") or []
    de_alta = [p for p in partes if p.get("categoria") == "alta"]
    resultado = (de_alta[0].get("resultado") or {}) if de_alta else {}
    ficha = resultado.get("ficha") or {}
    nuevos = [p.get("nombre") for p in productos
              if isinstance(p, dict) and (p.get("id") or 0) > 5]
    return [
        ("Filas del almacén tras la ingesta", str(filas)),
        ("GET /asistente/documentos: código HTTP", str(codigo("pregunta"))),
        ("La pregunta: citas", "; ".join(citas) or "ninguna"),
        ("POST /asistente/peticiones: código HTTP", str(codigo("alta"))),
        ("El alta: tareas del enrutado",
         ", ".join(p.get("categoria") or "?" for p in partes) or "ninguna"),
        ("El alta: camino", str(resultado.get("camino"))),
        ("El alta: ficha (nombre, precio)",
         f"{ficha.get('nombre')}, {ficha.get('precio')}"),
        ("La confirmación: código HTTP", str(codigo("confirmar"))),
        ("La confirmación: estado", str(confirmar.get("estado"))),
        ("GET /productos: productos", str(len(productos))),
        ("GET /productos: los nuevos", ", ".join(map(str, nuevos)) or "ninguno"),
    ]


def comparar(compose, kind):
    a, b = resumen(compose), resumen(kind)
    iguales = 0
    for (que, x), (_, y) in zip(a, b):
        marca = "igual" if x == y else "distinto"
        iguales += x == y
        print(f"{que}:")
        print(f"  Compose: {x}")
        print(f"  kind:    {y}")
        print(f"  {marca}")
    print(f"\nIguales: {iguales} de {len(a)}")


def main():
    orden, args = sys.argv[1], sys.argv[2:]
    {"gasto": gasto, "vistas": vistas, "comparar": comparar}[orden](*args)


if __name__ == "__main__":
    main()
