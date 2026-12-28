#!/usr/bin/env python3
"""La medida de las diez fichas del capítulo 5, la misma del capítulo 4 (la
usa ejecutar.sh; no es código de catalogo).

Lee <lote.jsonl>, una línea por correo con lo que devolvió
POST /asistente/fichas (código HTTP, cuerpo, segundos y las peticiones a
chat/completions que vio registro.py), y lo compara campo a campo con
ejemplos/documentos/correos/esperadas.json, con estas reglas:

- nombre: el mismo texto, carácter a carácter;
- precio: el mismo importe redondeado al céntimo;
- iva, unidades y garantiaMeses: el mismo valor;
- cada campo cae en una casilla: acierto (lo esperado no es null y la ficha da
  lo mismo), fallo (lo esperado no es null y la ficha da otro valor o null),
  nulo (lo esperado y la ficha son null) o inventado (lo esperado es null y la
  ficha da un valor);
- una ficha entera tiene sus cinco campos en acierto o nulo;
- un correo sin ficha (una respuesta que no es 200) se cuenta aparte, y sus
  campos no entran en las casillas.

Escribe la tabla en la salida estándar.

Uso: python3 medir.py <lote.jsonl> <esperadas.json> <cabecera>
"""
import json
import sys

CAMPOS = [("nombre", "nombre"), ("precio", "precio"), ("iva", "iva"),
          ("unidades", "unidades"), ("garantiaMeses", "garantia_meses")]


def igual(campo, esperado, obtenido):
    if campo == "precio":
        return round(esperado * 100) == round(obtenido * 100)
    return esperado == obtenido


def casilla(campo, esperado, obtenido):
    if esperado is None:
        return "nulo" if obtenido is None else "inventado"
    if obtenido is not None and igual(campo, esperado, obtenido):
        return "acierto"
    return "fallo"


def main():
    lote, esperadas, cabecera = sys.argv[1], sys.argv[2], sys.argv[3]
    esperado = json.load(open(esperadas, encoding="utf-8"))
    filas = [json.loads(l) for l in open(lote, encoding="utf-8") if l.strip()]
    cuenta = {"acierto": 0, "fallo": 0, "nulo": 0, "inventado": 0}
    enteras = sin_ficha = peticiones = 0
    tabla, notas = [], []
    for fila in filas:
        correo = fila["correo"]
        peticiones += len(fila["peticiones"])
        if fila["http"] != 200:
            sin_ficha += 1
            try:
                problema = json.loads(fila["cuerpo"])
                motivo = problema.get("title") or problema.get("error") or ""
                detalle = problema.get("detail") or "; ".join(
                    problema.get("errores", []))
            except ValueError:
                motivo, detalle = fila["cuerpo"][:60], ""
            tabla.append(f"{correo:<17}sin ficha: HTTP {fila['http']}")
            notas.append(f"{correo}, sin ficha: HTTP {fila['http']}, {motivo}"
                         + (f" ({detalle})" if detalle else ""))
            continue
        ficha = json.loads(fila["cuerpo"])
        marcas = []
        for clave, clave_esperada in CAMPOS:
            esp, obt = esperado[correo][clave_esperada], ficha.get(clave)
            c = casilla(clave, esp, obt)
            cuenta[c] += 1
            marcas.append(c)
            if c != "acierto" and c != "nulo":
                notas.append(f"{correo}, {clave}: se esperaba "
                             f"{json.dumps(esp, ensure_ascii=False)} y la "
                             f"ficha da {json.dumps(obt, ensure_ascii=False)}")
        if all(m in ("acierto", "nulo") for m in marcas):
            enteras += 1
        tabla.append(f"{correo:<17}" + "".join(f"{m:<10}" for m in marcas).rstrip())

    con_valor = cuenta["acierto"] + cuenta["fallo"]
    con_null = cuenta["nulo"] + cuenta["inventado"]
    print(cabecera)
    print("Comparación: nombre carácter a carácter; precio redondeado al "
          "céntimo;")
    print("iva, unidades y garantiaMeses, el mismo valor.")
    print()
    print(f"{'correo':<17}nombre    precio    iva       unidades  garantiaMeses")
    print("\n".join(tabla))
    print()
    print(f"Fichas que llegaron: {len(filas) - sin_ficha} de {len(filas)}; "
          f"campos contados: {con_valor + con_null}.")
    print(f"Acertados: {cuenta['acierto']} de {con_valor}; "
          f"fallados: {cuenta['fallo']} de {con_valor}.")
    print(f"Nulos correctos: {cuenta['nulo']} de {con_null}; "
          f"inventados: {cuenta['inventado']} de {con_null}.")
    print(f"Fichas enteras: {enteras} de {len(filas)}.")
    print(f"Peticiones al modelo que vio registro.py: {peticiones} "
          f"para {len(filas)} correos.")
    if notas:
        print()
        print("Lo que no es acierto ni nulo correcto:")
        for n in notas:
            print(f"- {n}")


main()
