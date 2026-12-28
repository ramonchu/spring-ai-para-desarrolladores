#!/usr/bin/env python3
"""Contrasta lo impreso en el apéndice B con lo que se ha ejecutado.

Uso: python3 comprobar.py <apendice.md> <repo> <chuleta-test.txt>

- Cada párrafo de cada bloque de Java está seguido en Chuleta.java.
- El BOM, los artefactos y las propiedades son los de los proyectos.
- Las sentencias de creación son las de las migraciones V5 y V6.
- El orden de cada advisor es el que dio getOrder() en ChuletaTest.
- Los valores por defecto de la tabla de herramientas son los del jar.
"""

import json
import pathlib
import re
import sys
import zipfile

md = pathlib.Path(sys.argv[1]).read_text()
repo = pathlib.Path(sys.argv[2])
salida = pathlib.Path(sys.argv[3]).read_text()
ejemplos = repo / "ejemplos"
fallos = []


def bloques(lenguaje):
    return re.findall(rf"^```{lenguaje}\n(.*?)^```$", md, re.M | re.S)


def lineas(texto):
    return "\n" + "\n".join(x.strip() for x in texto.splitlines()) + "\n"


java = lineas((ejemplos / "apendice-b/Chuleta.java").read_text())
parrafos = [p for b in bloques("java") for p in b.strip().split("\n\n")]
for parrafo in parrafos:
    if lineas(parrafo) not in java:
        fallos.append("Java que no está en Chuleta.java:\n" + parrafo)
print(f"Java: {len(bloques('java'))} bloques, {len(parrafos)} párrafos")

proyecto = ejemplos / "cap19/catalogo"
cliente = ejemplos / "cap15/asistente-mcp"
poms = (proyecto / "pom.xml").read_text() + (cliente / "pom.xml").read_text()
artefactos = set(re.findall(r"^\| `(spring-[a-z-]+)` +\|", md, re.M))
artefactos |= set(re.findall(
    r"`(?:org\.testcontainers:)?((?:spring-boot|testcontainers)-[a-z-]+)`",
    md))
for a in sorted(artefactos):
    if f"<artifactId>{a}</artifactId>" not in poms:
        fallos.append(f"Artefacto que no está en los pom.xml: {a}")
bom = bloques("xml")[0]
version = re.search(r"<spring-ai.version>(.*?)<", poms).group(1)
for trozo in ["<artifactId>spring-ai-bom</artifactId>",
              f"<version>{version}</version>", "<type>pom</type>",
              "<scope>import</scope>"]:
    if trozo not in bom:
        fallos.append(f"Falta en el BOM: {trozo}")
print(f"Artefactos: {len(artefactos)} y el BOM {version}")


def propiedades(texto):
    # Una línea acabada en \ sigue en la siguiente, como en .properties.
    texto = re.sub(r"\\\n[ \t]*", "", texto)
    return [x.strip() for x in texto.splitlines()
            if x.strip() and not x.startswith("#")]


recursos = "src/main/resources"
reales = set()
for f in [proyecto / recursos / "application.properties",
          proyecto / recursos / "application-segundo-modelo.properties",
          ejemplos / "cap15/catalogo" / recursos / "application.properties",
          cliente / recursos / "application.properties"]:
    reales.update(propiedades(f.read_text()))
impresas = [x for b in bloques("properties") for x in propiedades(b)]
for x in impresas:
    if x not in reales:
        fallos.append(f"Propiedad que no está en los proyectos: {x}")
print(f"Propiedades: {len(impresas)}")


def normal(sql):
    return re.sub(r"\s+", " ", re.sub(r"--.*", "", sql)).strip()


migraciones = "".join(
    (proyecto / recursos / f"db/migration/{n}.sql").read_text()
    for n in ["V5__vectores", "V6__texto_completo"])
sentencias = [s.strip() for s in normal(bloques("sql")[0]).split(";")
              if s.strip()]
for s in sentencias:
    if s not in normal(migraciones):
        fallos.append(f"SQL que no está en las migraciones: {s}")
print(f"SQL de creación: {len(sentencias)} sentencias")

ordenes = dict(re.findall(r"CHULETA orden (\w+) = (.+)", salida))
tabla = re.findall(
    r"^\| `(\w+Advisor|LimitePorMinuto|TextoDelJuez)` +\| `([^`]+)`", md,
    re.M)
for nombre, orden in tabla:
    if ordenes.get(nombre) != orden:
        fallos.append(f"{nombre}: la tabla dice {orden} y getOrder(), "
                      f"{ordenes.get(nombre)}")
if len(tabla) != len(ordenes):
    fallos.append(f"Tabla con {len(tabla)} advisors; ejecutados {len(ordenes)}")
print(f"Advisors: {len(tabla)}")

jar = pathlib.Path.home() / (
    ".m2/repository/org/springframework/ai/spring-ai-autoconfigure-model-tool/"
    f"{version}/spring-ai-autoconfigure-model-tool-{version}.jar")
metadatos = json.loads(zipfile.ZipFile(jar).read(
    "META-INF/spring-configuration-metadata.json"))
defectos = {p["name"]: p.get("defaultValue") for p in metadatos["properties"]}
filas = re.findall(
    r"^\| `((?:limits|throw|confirmation)[\w.-]+)` +\| `?(\w+)`?", md, re.M)
for nombre, valor in filas:
    real = defectos.get("spring.ai.tools." + nombre)
    if str(real).lower() != valor:
        fallos.append(f"{nombre}: {valor} impreso y {real} en el jar")
print(f"Valores por defecto de spring.ai.tools: {len(filas)}")

print()
print("\n".join(fallos) if fallos else "Sin diferencias.")
sys.exit(1 if fallos else 0)
