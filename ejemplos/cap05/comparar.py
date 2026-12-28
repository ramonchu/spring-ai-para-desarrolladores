#!/usr/bin/env python3
"""Los dos modelos del capítulo 5, campo a campo (la usa ejecutar.sh; no es
código de catalogo).

Lee dos lotes de los diez correos, <libro.jsonl> con el modelo del libro y
<segundo.jsonl> con el segundo, los que escribe ejecutar.sh para medir.py, y
pone cada campo de cada correo en su casilla con las mismas reglas que
medir.py: A acierto, F fallo, N nulo
correcto, I inventado y «-» si el correo no dio ficha. Cada celda lleva la
casilla del modelo del libro y la del segundo, en ese orden («A/F»). Después
cuenta en cuántos campos dan los dos el mismo valor y lista aquellos en que
no, con los dos valores y el esperado.

Uso: python3 comparar.py <libro.jsonl> <segundo.jsonl> <esperadas.json> <cabecera>
"""
import json
import sys

CAMPOS = [("nombre", "nombre"), ("precio", "precio"), ("iva", "iva"),
          ("unidades", "unidades"), ("garantiaMeses", "garantia_meses")]
LETRA = {"acierto": "A", "fallo": "F", "nulo": "N", "inventado": "I"}


def igual(campo, a, b):
    if a is None or b is None:
        return a is None and b is None
    if campo == "precio":
        return round(a * 100) == round(b * 100)
    return a == b


def casilla(campo, esperado, obtenido):
    if esperado is None:
        return "nulo" if obtenido is None else "inventado"
    return "acierto" if igual(campo, esperado, obtenido) else "fallo"


def fichas(lote):
    leidas = {}
    for linea in open(lote, encoding="utf-8"):
        if linea.strip():
            fila = json.loads(linea)
            leidas[fila["correo"]] = (json.loads(fila["cuerpo"])
                                      if fila["http"] == 200 else None)
    return leidas


def texto(valor):
    return json.dumps(valor, ensure_ascii=False)


def main():
    libro, segundo = fichas(sys.argv[1]), fichas(sys.argv[2])
    esperado = json.load(open(sys.argv[3], encoding="utf-8"))
    print(sys.argv[4])
    print("Casillas: A acierto, F fallo, N nulo correcto, I inventado, "
          "- sin ficha;")
    print("en cada celda, el modelo del libro / el segundo modelo.")
    print()
    print(f"{'correo':<17}nombre  precio  iva     unidades  garantiaMeses")
    mismos = comparados = 0
    distintos = []
    for correo in sorted(esperado):
        if not correo[:2].isdigit():
            continue
        celdas = []
        for clave, clave_esperada in CAMPOS:
            esp = esperado[correo][clave_esperada]
            marcas = []
            valores = []
            for ficha in (libro.get(correo), segundo.get(correo)):
                if ficha is None:
                    marcas.append("-")
                    valores.append(None)
                else:
                    valores.append(ficha.get(clave))
                    marcas.append(LETRA[casilla(clave, esp, ficha.get(clave))])
            celdas.append("/".join(marcas))
            if "-" not in marcas:
                comparados += 1
                if igual(clave, valores[0], valores[1]):
                    mismos += 1
                else:
                    distintos.append(
                        f"{correo}, {clave}: libro {texto(valores[0])}, "
                        f"segundo {texto(valores[1])} "
                        f"(esperado {texto(esp)})")
        anchos = [8, 8, 8, 10, 0]
        print(f"{correo:<17}" + "".join(
            f"{c:<{a}}" for c, a in zip(celdas, anchos)).rstrip())
    sin = [c for c in sorted(esperado) if c[:2].isdigit()
           and (libro.get(c) is None or segundo.get(c) is None)]
    print()
    print(f"Campos con ficha de los dos modelos: {comparados}.")
    print(f"Con el mismo valor: {mismos}; con valores distintos: "
          f"{comparados - mismos}.")
    if sin:
        print("Correos sin ficha de alguno de los dos: " + ", ".join(sin) + ".")
    if distintos:
        print()
        print("Campos en que los dos modelos dan valores distintos:")
        for d in distintos:
            print(f"- {d}")


main()
