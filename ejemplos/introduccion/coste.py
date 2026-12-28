#!/usr/bin/env python3
"""Lo que han hecho y costado los guiones del libro (lo cita la
introducción).

Lee ejemplos/capNN/salidas/registro.jsonl, lo que el registro.py de cada
capítulo guardó en la última ejecución completa de su guion, y suma, por
capítulo, las peticiones POST a modelos gratuitos (y cuántas volvieron
con 429), las de embeddings y el usage.cost de cada respuesta. No llama
a ningún modelo. El capítulo 1 no tiene registro (sus peticiones van con
curl, sin intermediario, y ninguna es de pago): sus 17 a gratuitos son
las que cuenta su texto.

Uso: python3 ejemplos/introduccion/coste.py
"""
import json
import pathlib
import re

EJEMPLOS = pathlib.Path(__file__).resolve().parent.parent
COSTE = re.compile(r'"cost":\s*([0-9.eE+-]+)')


def capitulo(registro):
    gratis = con_429 = embeddings = 0
    coste = 0.0
    with registro.open(encoding="utf-8") as lineas:
        for linea in lineas:
            r = json.loads(linea)
            if r["metodo"] != "POST":
                continue
            peticion = r.get("peticion")
            modelo = ""
            if isinstance(peticion, dict):
                modelo = peticion.get("model", "")
            if r["ruta"].endswith("/embeddings"):
                embeddings += 1
            elif modelo.endswith(":free"):
                gratis += 1
                con_429 += r["codigo"] == 429
            respuesta = r.get("respuesta")
            if not isinstance(respuesta, str):
                respuesta = json.dumps(respuesta)
            # En una respuesta por partes, usage va en la última.
            hallados = COSTE.findall(respuesta.replace('\\"', '"'))
            if hallados:
                coste += float(hallados[-1])
    return gratis, con_429, embeddings, coste


def fila(nombre, gratis, con_429, embeddings, coste):
    print(f"{nombre:>8} {gratis:>9} {con_429:>6} {embeddings:>11} "
          f"{coste:.8f}")


print("capítulo gratuitas con429  embeddings usage.cost ($)")
total = [17, 0, 0, 0.0]
fila("1", *total)
for numero in range(2, 20):
    datos = capitulo(
        EJEMPLOS / f"cap{numero:02}" / "salidas" / "registro.jsonl")
    fila(str(numero), *datos)
    total = [a + b for a, b in zip(total, datos)]
fila("total", *total)
