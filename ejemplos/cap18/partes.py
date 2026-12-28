#!/usr/bin/env python3
"""Cuándo llega cada parte de una respuesta por partes (no es código del
capítulo: lo usa ejecutar.sh con curl -N).

Lanza la orden que recibe (curl -N … contra
/asistente/conversaciones/{id}/stream) y escribe cada línea que saca, en
cuanto llega, con los segundos desde que se lanzó, con coma decimal. Al
final, los eventos con texto (los bloques de líneas data: separados por
una línea vacía), cuándo llegó la primera línea data: con texto, la última
y cuándo acabó la orden, con su código de salida; y el texto de todos los
eventos juntos, como lo juntaría un cliente de eventos del servidor (sin el
espacio que sigue a «data:» y con un salto de línea entre dos líneas data:
del mismo evento).

Uso: python3 partes.py <orden…>
"""
import subprocess
import sys
import time


def coma(segundos):
    return f"{segundos:.2f}".replace(".", ",")


def main():
    inicio = time.monotonic()
    proceso = subprocess.Popen(sys.argv[1:], stdout=subprocess.PIPE)
    eventos, evento = [], []
    primera = ultima = None
    for crudo in proceso.stdout:
        ahora = time.monotonic() - inicio
        linea = crudo.decode("utf-8", "replace").rstrip("\r\n")
        print(f"{coma(ahora):>7} s | {linea}", flush=True)
        if linea.startswith("data:"):
            dato = linea[len("data:"):]
            dato = dato[1:] if dato.startswith(" ") else dato
            evento.append(dato)
            if dato:
                primera = ahora if primera is None else primera
                ultima = ahora
        elif linea == "" and evento:
            eventos.append("\n".join(evento))
            evento = []
    if evento:
        eventos.append("\n".join(evento))
    codigo = proceso.wait()
    fin = time.monotonic() - inicio
    print()
    print(f"Eventos con texto: {sum(1 for e in eventos if e)}")
    if primera is None:
        print("Ninguna línea data: con texto.")
    else:
        print(f"Primera parte con texto a {coma(primera)} s; "
              f"última a {coma(ultima)} s")
    print(f"La orden acabó a {coma(fin)} s, con el código {codigo}")
    print("Texto de todos los eventos juntos:")
    print("".join(eventos))
    sys.exit(codigo)


if __name__ == "__main__":
    main()
