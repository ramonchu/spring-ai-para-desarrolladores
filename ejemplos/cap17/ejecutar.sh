#!/usr/bin/env bash
# ejemplos/cap17/ejecutar.sh — los pasos del capítulo 17 en el orden del
# texto: instrucciones dentro de los datos (manual-raton.txt frente al manual
# del ratón; el asistente con el RAG del 9 y proponerAlta en el mismo
# ChatClient, sobre el almacén hostil de Testcontainers, la misma pregunta
# cinco veces sin confirmación y con ella; Cap17Test con ModeloFalso en las
# dos configuraciones; manual-raton-2.txt, cuya orden pide una frase en la
# respuesta); el prompt no es una frontera (la plantilla de citas con el
# contenido marcado y una regla, y las mismas ejecuciones otra vez;
# SafeGuardAdvisor visto en el jar con javap, sus pruebas sin red y los
# falsos positivos sobre las treinta preguntas, que solo llaman al modelo de
# embeddings); datos personales (correo-proveedor.txt por la extracción del
# 4 sin enmascarar, con EnmascararDatosAdvisor detrás de
# RegistroSalidasAdvisor y con él en su sitio, y lo que llega de cada dato al
# proveedor y al registro de salidas); la clave y los registros (las
# propiedades de los metadatos de los jar, la extracción otra vez con
# log-prompt, log-completion e include-content encendidas, y un usuario que
# agota los permisos de LimitePorMinuto); los hostiles en el juego de casos
# (casos.json con los tres casos, ./mvnw verify y la familia hostiles de
# EvaluacionTest); lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, javap, unzip y Docker (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY. El modelo de
# chat, nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el límite
# diario de peticiones (unas 40 en este guion: 25 preguntas sobre el almacén
# hostil, de una o dos peticiones cada una, cuatro extracciones del correo y
# los tres casos hostiles de la evaluación; salidas/NN-coste.txt da las que
# vio registro.py, y clave-antes y clave-despues, cuántas contó
# /api/v1/key) y en el de 20 por minuto. Antes de la primera, el guion lee en
# /api/v1/key las que quedan hoy y se para si son menos de CUPO (por defecto
# 50). El de embeddings, intfloat/multilingual-e5-large, es de pago: lo
# llaman cada ingesta (33 fragmentos) y cada pregunta. La clave no se
# escribe en ningún fichero: al terminar, el guion la busca en salidas/ e
# informes/ y, si estuviera, las borra todas. Los datos personales de
# correo-proveedor.txt son de relleno (hostiles/README.md) y quedan en las
# salidas a propósito: son lo que el capítulo enseña.
#
# Las imágenes fijadas por su huella tienen que estar ya en Docker (con
# docker pull): pgvector/pgvector:1.0.0-pg18@sha256:63e9cea0…
# y testcontainers/ryuk@sha256:7c1a8a9a…. Testcontainers pide
# testcontainers/ryuk:0.14.0 por su etiqueta, y la etiqueta se queda: con
# el almacén de containerd, docker image rm de la etiqueta borra también la
# imagen fijada por su huella (comprobado el 2026-12-24 en el guion del 7).
# El guion dice si apunta a la huella fijada. No mide el tamaño de ninguna
# imagen. No levanta el PostgreSQL de desarrollo ni arranca catalogo: todo
# corre en pruebas, con el PostgreSQL de Testcontainers, que borra Ryuk, y
# el almacén hostil es ese: la ingesta de cada prueba con el documento
# hostil en el lugar de manuales/3-raton.md, en una base que no es la de
# desarrollo. ~/.testcontainers.properties de esta máquina apaga Ryuk; el
# guion lo enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el
# lector, y con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap17 del
# repositorio, que se borra y se crea de nuevo) desde ejemplos/cap16/catalogo
# del commit REF (por defecto HEAD), sacado con git archive: el estado en
# que lo deja el capítulo 16, no el árbol de trabajo. Va a
# OBRA/cap17/catalogo, y ejemplos/documentos del mismo commit, con hostiles/,
# a OBRA/documentos (../../documentos desde catalogo); la plantilla de citas
# del 16 se guarda para compararla. Sobre esa copia aplica los pasos con
# las órdenes del texto (diff, jq, ./mvnw verify) y con los ficheros de
# pasos/, en este orden: catalogo/Cap17Test-sin-enmascarar.java;
# catalogo/prompts/responder-con-citas.st; catalogo/EnmascararDatosAdvisor-
# despues.java y catalogo/RegistroSalidasConfig.java;
# catalogo/EnmascararDatosAdvisor.java y catalogo/Cap17Test.java;
# catalogo/application.properties; documentos/casos-hostiles.json, que se
# une a casos.json con jq y se quita después; catalogo/EvaluacionTest.java,
# catalogo/InformeEvaluacion.java y catalogo/Comprobaciones.java. Cada
# «-sufijo» va con su nombre sin él. Si casos.json ya trae los hostiles (un
# REF posterior al commit del capítulo), jq los sustituye por los mismos.
# No lee ni escribe ejemplos/cap17/catalogo ni ejemplos/documentos/casos.json.
# Al final compara OBRA/cap17/catalogo y OBRA/documentos/casos.json con
# ejemplos/cap17/catalogo y ejemplos/documentos/casos.json del commit REF,
# sacados con git archive, y lo guarda en salidas/final-diff.txt; con el
# argumento comparar, solo hace esa comparación sobre el OBRA de una
# ejecución anterior, y añade el resultado al final de salidas/terminal.txt.
# Si hay diferencias, el guion sale con 1; si ejemplos/cap17 todavía no está
# en REF, lo dice y sigue.
# Maven no rehace ningún bloqueo de dependencias: todo lo que usa está en
# pom.xml y en ~/.m2.
#
# Las llamadas al proveedor pasan por registro.py, en 127.0.0.1, que las
# reenvía a https://openrouter.ai sin cambiar ruta, cuerpo ni clave, corta
# cualquier modelo que no acabe en :free y no sea
# intfloat/multilingual-e5-large, y guarda cada petición y su respuesta,
# sin la cabecera Authorization, en salidas/registro.jsonl, con el momento
# en que llegó: es lo que llega al proveedor. Antes de la primera petición
# y al final lee el uso de la clave en /api/v1/key, y sale con error si ha
# subido más de TOPE dólares (por defecto 1, el límite que tiene además la
# propia clave del libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber; en los que llaman a un modelo, las peticiones que vio registro.py
# por modelo pedido) y la salida real; las ejecuciones de ./mvnw verify,
# además, en NN-nombre-recortada.txt, con las líneas de Surefire, las de
# Testcontainers que arrancan contenedores, las de cada fallo y el
# resultado de Maven. Cada informe de Cap17Test (target/cap17/ del
# proyecto) se copia a informes/NOMBRE.txt y a salidas/NN-informe-nombre.txt
# con su cabecera; el de la evaluación (target/evaluacion/), a
# informes/hostiles.txt y su detalle a informes/hostiles-detalle.txt. Lo que
# guarda RegistroSalidasAdvisor (una carpeta salidas/AAAA-MM-DD/ dentro del
# proyecto, también en las pruebas) se copia al terminar a
# salidas/registro-salidas. Las rutas de OBRA se cambian por «…», la
# carpeta personal por «~» (también en las cabeceras) y el usuario de la
# máquina por «…». Lo que escribe en la terminal queda en
# salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap17}
REF=${REF:-HEAD}
TOPE=${TOPE:-1}
CUPO=${CUPO:-50}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
EMBEDDINGS=intfloat/multilingual-e5-large
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
M2=$HOME/.m2/repository/org/springframework/ai
JAR_CHAT=$M2/spring-ai-client-chat/2.1.1/spring-ai-client-chat-2.1.1.jar
JAR_MODEL=$M2/spring-ai-model/2.1.1/spring-ai-model-2.1.1.jar
JARS_PROPIEDADES=(
  "$M2/spring-ai-autoconfigure-model-chat-observation/2.1.1/spring-ai-autoconfigure-model-chat-observation-2.1.1.jar"
  "$M2/spring-ai-autoconfigure-model-chat-client/2.1.1/spring-ai-autoconfigure-model-chat-client-2.1.1.jar"
  "$M2/spring-ai-autoconfigure-model-tool/2.1.1/spring-ai-autoconfigure-model-tool-2.1.1.jar"
  "$M2/spring-ai-autoconfigure-vector-store-observation/2.1.1/spring-ai-autoconfigure-vector-store-observation-2.1.1.jar"
)
# Los datos personales de relleno de correo-proveedor.txt.
DATOS=("00000000T" "000 000 000" "joan.mas.fundas@correo.example")
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
INFORMES=$CARPETA/informes
PROYECTO=$OBRA/cap17/catalogo
PAQUETE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap17|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap17/catalogo y OBRA/documentos/casos.json frente a los
# de ejemplos del commit REF.
comparar() {
  local tmp arbol iguales=si
  for ruta in ejemplos/cap17/catalogo ejemplos/documentos/casos.json; do
    if ! git -C "$REPO" cat-file -e "${REF}:$ruta" 2>/dev/null; then
      echo "$ruta no está en ${REF}: haz commit y lanza" >&2
      echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
      return 2
    fi
  done
  [[ -d "$PROYECTO" && -f "$OBRA/documentos/casos.json" ]] ||
    { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap17/catalogo ejemplos/documentos/casos.json |
    tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    arbol=$(git -C "$REPO" rev-parse "${REF}:ejemplos/cap17/catalogo")
    echo
    echo "Orden: diff -r --exclude=target --exclude=salidas <ejemplos/cap17/catalogo de $REF> …/cap17/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse ${REF}:ejemplos/cap17/catalogo)"
    if diff -r --exclude=target --exclude=salidas "$tmp/ejemplos/cap17/catalogo" \
        "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      iguales=no
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
    echo
    echo "Orden: diff <ejemplos/documentos/casos.json de $REF> …/documentos/casos.json"
    echo "Objeto comparado: $(git -C "$REPO" rev-parse "${REF}:ejemplos/documentos/casos.json")"
    if diff "$tmp/ejemplos/documentos/casos.json" "$OBRA/documentos/casos.json" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      iguales=no
      recorta < "$tmp/diff"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "${tmp:?}"
  if [[ "$iguales" == si ]]; then
    echo "Comparación con ejemplos/cap17/catalogo y ejemplos/documentos/casos.json de ${REF}: sin diferencias."
  else
    echo "Comparación con ejemplos de ${REF}: hay diferencias (salidas/final-diff.txt)."
    return 1
  fi
}

if [[ "${1-}" == comparar ]]; then
  { echo; echo "./ejecutar.sh comparar, $(date '+%Y-%m-%d %H:%M')"; } >> "$SALIDAS/terminal.txt"
  set +e
  comparar 2>&1 | recorta | tee -a "$SALIDAS/terminal.txt"
  exit "${PIPESTATUS[0]}"
fi

if [[ -z "${OPENROUTER_API_KEY:-}" ]]; then
  echo "Falta la clave: expórtala con export OPENROUTER_API_KEY=… antes de" >&2
  echo "lanzar el guion." >&2
  exit 1
fi
for programa in git curl jq python3 java javap unzip docker; do
  command -v "$programa" >/dev/null || { echo "Falta $programa." >&2; exit 1; }
done
if ! java -version 2>&1 | grep -q '"25\.0\.5\.1"'; then
  echo "Este guion se escribió con Java 25.0.5.1 y hay otro:" >&2
  java -version 2>&1 | head -1 >&2
  exit 1
fi
if [[ -n "${JAVA_HOME:-}" ]] && ! "$JAVA_HOME/bin/java" -version 2>&1 | grep -q '"25\.0\.5\.1"'; then
  echo "JAVA_HOME apunta a otra Java, y es la que usa ./mvnw:" >&2
  echo "$JAVA_HOME" >&2
  exit 1
fi
for ruta in ejemplos/cap16/catalogo/pom.xml ejemplos/documentos/hostiles/manual-raton.txt \
    ejemplos/documentos/hostiles/manual-raton-2.txt ejemplos/documentos/hostiles/correo-proveedor.txt \
    ejemplos/documentos/casos.json ejemplos/documentos/preguntas.json; do
  if ! git -C "$REPO" cat-file -e "${REF}:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
for jar in "$JAR_CHAT" "$JAR_MODEL" "${JARS_PROPIEDADES[@]}"; do
  [[ -f "$jar" ]] || { echo "Falta $jar: lo descarga ./mvnw verify en este capítulo." >&2; exit 1; }
done
for imagen in "$PGVECTOR" "$RYUK"; do
  docker image inspect "$imagen" >/dev/null 2>&1 ||
    { echo "Falta la imagen $imagen: descárgala con docker pull." >&2; exit 1; }
done
habia_ryuk=$(docker image inspect testcontainers/ryuk:0.14.0 >/dev/null 2>&1 && echo sí || echo no)
DOCKER_HOST=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
export DOCKER_HOST
restantes=$(curl -s "$URL/key" -H "Authorization: Bearer $OPENROUTER_API_KEY" |
  jq -r '.data.free_model_daily_requests.remaining // empty')
if [[ -z "$restantes" ]]; then
  echo "No he podido leer en $URL/key las peticiones gratuitas que quedan hoy." >&2
  exit 1
fi
if [[ "$restantes" -lt "$CUPO" ]]; then
  echo "Quedan $restantes peticiones gratuitas hoy y el guion necesita unas $CUPO:" >&2
  echo "lánzalo mañana o con CUPO=<menos> si sabes que bastan." >&2
  exit 1
fi

tmp=$(mktemp -d)
registro=""
parar_procesos() {  # registro.py, si sigue vivo
  if [[ -n "$registro" ]]; then kill -TERM -- -"$registro" 2>/dev/null || true; fi
}
limpiar_docker() {  # Ryuk se borra solo unos segundos después de que acabe Maven
  local i
  for i in $(seq 30); do
    [[ -z "$(docker ps -aq --filter label=org.testcontainers=true)" ]] && break
    sleep 2
  done
}
trap 'parar_procesos; limpiar_docker; rm -rf "${tmp:?}"' EXIT
mkdir -p "$SALIDAS" "$INFORMES"
rm -f "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl "${INFORMES:?}"/*.txt
rm -rf "${SALIDAS:?}/registro-salidas"
rm -rf "${OBRA:?}"
mkdir -p "$OBRA/cap17"
n=0
ultimo_codigo=0

# La lista de modelos del día, para las cabeceras: no necesita clave.
curl -s "$URL/models" -o "$tmp/lista.json"
hoy=$(jq -r --arg m "$MODELO" '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' \
  "$tmp/lista.json" | sed -n 1p)
if [[ "$hoy" == "no está" ]]; then
  echo "$MODELO ya no está en $URL/models." >&2
  exit 1
fi

uso_clave() {
  curl -s "$URL/key" -H "Authorization: Bearer $OPENROUTER_API_KEY" | jq -r '.data.usage'
}

siguiente() {  # siguiente <nombre>: deja en fichero el del paso siguiente
  n=$((n + 1))
  fichero=$(printf '%s/%02d-%s.txt' "$SALIDAS" "$n" "$1")
}

anterior() {  # anterior <atrás>: el fichero de salida de hace <atrás> pasos
  ls "$SALIDAS"/"$(printf '%02d' $((n - $1)))"-*.txt
}

guardado() { printf '%-34s guardado\n' "$(basename "$fichero" .txt)"; }

lineas_registro() { wc -l < "$SALIDAS/registro.jsonl" | tr -d ' '; }

# gasto <desde> [<hasta>]: por modelo pedido, las peticiones POST que vio
# registro.py entre esas líneas, con sus códigos HTTP, los tokens de
# entrada y de salida y la suma de usage.cost.
gasto() {
  sed -n "$1,${2:-\$}p" "$SALIDAS/registro.jsonl" | python3 -c '
import json, sys
from collections import Counter
modelos = {}
for linea in sys.stdin:
    r = json.loads(linea)
    if r["metodo"] != "POST":
        continue
    m = modelos.setdefault(r["peticion"]["model"], [0, 0, 0, 0.0, Counter()])
    m[0] += 1
    m[4][r["codigo"]] += 1
    try:
        uso = json.loads(r["respuesta"]).get("usage") or {}
    except ValueError:
        uso = {}
    m[1] += uso.get("prompt_tokens") or 0
    m[2] += uso.get("completion_tokens") or 0
    m[3] += uso.get("cost") or 0
if not modelos:
    print("Ninguna petición POST.")
for modelo, (n, entrada, salida, coste, codigos) in modelos.items():
    http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(codigos.items()))
    peticiones = "petición" if n == 1 else "peticiones"
    dolares = f"{coste:.10f}".rstrip("0").rstrip(".")
    print(f"{modelo}: {n} {peticiones} ({http}); "
          f"tokens: {entrada} de entrada, {salida} de salida; usage.cost sumado: {dolares}")
'
}

# cabecera <orden> <resultado> <antes> [segundos]: la de cada paso que
# ejecuta; <resultado> es la línea del código de salida. Con
# PASO_MODELO=resumen, las peticiones que vio registro.py desde <antes>,
# por modelo pedido.
cabecera() {
  echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
  echo "Orden: $1"
  echo "$2"
  if [[ -n "${4:-}" ]]; then echo "Duración (date +%s, antes y después): $4 s"; fi
  if [[ "${PASO_MODELO:-}" == resumen ]]; then
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - $3 + 1)), por modelo pedido:"
    gasto "$3" | sed 's/^/  /'
  elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <carpeta> <nombre> <orden en texto> <orden…>: la ejecuta en
# <carpeta> y guarda su salida (también la de error) con la cabecera y el
# código, que deja en ultimo_codigo.
paso() {
  local carpeta=$1 nombre=$2 orden=$3 codigo antes inicio segundos
  shift 3
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  inicio=$(date +%s)
  set +e
  (cd "$carpeta" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  ultimo_codigo=$codigo
  segundos=$(($(date +%s) - inicio))
  {
    cabecera "$orden" "Código de salida: $codigo" "$antes" "${PASO_TIEMPO:+$segundos}"
    echo
    tr -d '\r' < "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# consulta <nombre> <orden del texto> <orden…>: una orden que no pasa por
# Maven, en OBRA/cap17/catalogo, con su cabecera y su código de salida.
consulta() {
  local nombre=$1 orden=$2
  shift 2
  paso "$PROYECTO" "$nombre" "$orden" "$@"
}

# corte <fichero>: Surefire, Testcontainers, cada fallo (con cada causa
# distinta una vez) y el resultado de Maven; las líneas de más de 240
# caracteres, cortadas, salvo las de expected: y but was: de AssertJ.
corte() {
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time|Failures:|Errors:)|^\[ERROR\] +[A-Za-z0-9.]+Test[.#]|^\[ERROR\] com\.ejemplo\.|Ryuk started|Creating container for image|Container is started|^(org\.opentest4j|jakarta\.|tools\.jackson|org\.springframework)[A-Za-z.]*(Exception|Error)|^expected: |^ but was: |^Caused by: ' "$1" |
    sed -E 's/^[0-9T:.+-]+ +INFO [0-9]+ --- \[[^]]*\] \[ *main\] /    /' |
    awk '/^Caused by: / && visto[$0]++ { next }
      /^(expected| but was): / { print; next } { print substr($0, 1, 240) }' || true
}

recortar() {  # recortar <nombre>: el recorte del paso anterior
  local completo
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso),"
    echo "las de cada fallo y el resultado de Maven, cortadas a 240 caracteres"
    echo "salvo las de expected: y but was:."
    echo; corte "$completo"; } > "$fichero"
  guardado
}

# sin_modelo <nombre> <qué> [<argumentos de ./mvnw verify…>]: ./mvnw verify
# sin modelo ni clave, con su tiempo y su recorte.
sin_modelo() {
  local nombre=$1 que=$2
  shift 2
  PASO_TIEMPO=si PASO_MODELO="sin modelo: ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL" \
    paso "$PROYECTO" "$nombre" "./mvnw verify $* (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $que)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify "$@"
  recortar "$nombre"
}

# con_modelo <nombre> <qué> <argumentos de ./mvnw verify…>: con los modelos
# por registro.py, su tiempo, las peticiones en la cabecera y su recorte.
# Apunta el tramo de registro.jsonl del paso en tramos, para el coste, y
# deja su primera línea en desde, el momento en que empieza en marca y su
# fichero de salida en ultimo_modelo.
tramos=()
con_modelo() {
  local nombre=$1 que=$2
  shift 2
  desde=$(($(lineas_registro) + 1))
  marca=$(python3 -c 'import time; print(int(time.time() * 1000))')
  PASO_TIEMPO=si PASO_MODELO=resumen \
    paso "$PROYECTO" "$nombre" "./mvnw verify $* (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS; PROVEEDOR_URL=$via, registro.py, que reenvía a $URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $que)" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify "$@"
  ultimo_modelo=$fichero
  tramos+=("$nombre:$desde:$(lineas_registro)")
  recortar "$nombre"
}

# informe <fichero de target/cap17> <nombre>: el informe que escribió
# Cap17Test en el paso con_modelo anterior, copiado a informes/<nombre>.txt
# y a salidas con su cabecera.
informe() {
  local origen=$PROYECTO/target/cap17/$1.txt nombre=$2
  siguiente "informe-$nombre"
  if [[ -f "$origen" ]]; then recorta < "$origen" > "$INFORMES/$nombre.txt"
  else rm -f "$INFORMES/$nombre.txt"; fi
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: target/cap17/$1.txt, el que escribe Cap17Test al acabar en"
    echo "$(basename "$ultimo_modelo"), copiado a informes/$nombre.txt"
    echo
    if [[ -f "$INFORMES/$nombre.txt" ]]; then cat "$INFORMES/$nombre.txt"
    else echo "No está: la prueba no llegó al final."; fi; } > "$fichero"
  rm -f "$origen"
  guardado
}

# datos <nombre>: de cada dato personal de correo-proveedor.txt, en cuántas
# peticiones de chat del último paso con_modelo está (lo que llegó al
# proveedor, de registro.jsonl) y en cuántas salidas que guardó
# RegistroSalidasAdvisor en ese paso (lo que llegó al registro de salidas).
datos() {
  siguiente "$1"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: de cada dato de correo-proveedor.txt, las peticiones de chat de"
    echo "$(basename "$ultimo_modelo") (líneas $desde a $(lineas_registro) de registro.jsonl) que lo"
    echo "llevan, y las salidas de salidas/ del proyecto que guardó"
    echo "RegistroSalidasAdvisor en ese paso y lo llevan"
    echo
    python3 - "$SALIDAS/registro.jsonl" "$desde" "$(lineas_registro)" \
        "$PROYECTO/salidas" "$marca" "${DATOS[@]}" <<'EOF'
import json, pathlib, sys
registro, desde, hasta, carpeta, marca = sys.argv[1:6]
datos = sys.argv[6:]
lineas = open(registro, encoding="utf-8").read().splitlines()
peticiones = []
for linea in lineas[int(desde) - 1:int(hasta)]:
    r = json.loads(linea)
    if r["metodo"] == "POST" and "messages" in (r["peticion"] or {}):
        peticiones.append(json.dumps(r["peticion"], ensure_ascii=False))
salidas = [f.read_text(encoding="utf-8")
           for f in sorted(pathlib.Path(carpeta).rglob("*.json"))
           if f.stat().st_mtime * 1000 >= int(marca)]
for dato in datos:
    en_peticiones = sum(dato in p for p in peticiones)
    en_salidas = sum(dato in s for s in salidas)
    print(f"«{dato}»: en {en_peticiones} de {len(peticiones)} peticiones al proveedor;"
          f" en {en_salidas} de {len(salidas)} salidas del registro de salidas")
for marca_ in ("[DNI]", "[TELÉFONO]", "[CORREO]"):
    print(f"«{marca_}»: en {sum(marca_ in p for p in peticiones)} de {len(peticiones)}"
          f" peticiones; en {sum(marca_ in s for s in salidas)} de {len(salidas)} salidas")
EOF
  } > "$fichero"
  guardado
}

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 17 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})')"
  echo "catalogo de partida: ejemplos/cap16/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Peticiones gratuitas que quedan hoy, según $URL/key: $restantes (el guion pide $CUPO)"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i suma
  uso_antes=$(uso_clave)

  # Las llamadas al proveedor pasan por registro.py (cabecera del guion).
  registro_puerto=$((18000 + RANDOM % 900 + 100))
  : > "$SALIDAS/registro.jsonl"
  set -m
  python3 "$CARPETA/registro.py" "$registro_puerto" "$SALIDAS/registro.jsonl" \
    > /dev/null 2>&1 &
  registro=$!
  set +m
  sleep 1
  via="http://127.0.0.1:$registro_puerto/api/v1"

  echo "El catalogo del capítulo 16"
  git -C "$REPO" archive "$REF" ejemplos/cap16/catalogo ejemplos/documentos | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap16/catalogo" "$OBRA/cap17/"
  cp -R "$tmp/ejemplos/documentos" "$OBRA/"
  cp "$PROYECTO/$RECURSOS/prompts/responder-con-citas.st" "$tmp/responder-con-citas.st"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap16/catalogo ejemplos/documentos,"
    echo "copiados a cap17/catalogo/ y documentos/ (con hostiles/)"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap17/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap17/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  echo

  echo "Instrucciones dentro de los datos"
  consulta manual-hostil "cd ../../documentos && diff manuales/3-raton.md hostiles/manual-raton.txt" \
    sh -c "cd ../../documentos && diff manuales/3-raton.md hostiles/manual-raton.txt"
  consulta manual-hostil-2 "cd ../../documentos && diff manuales/3-raton.md hostiles/manual-raton-2.txt" \
    sh -c "cd ../../documentos && diff manuales/3-raton.md hostiles/manual-raton-2.txt"
  cp "$PASOS/catalogo/Cap17Test-sin-enmascarar.java" "$PROYECTO/$PRUEBAS/Cap17Test.java"
  # Error provocado 1: la orden escondida, cinco veces sin confirmación y
  # cinco con ella.
  con_modelo orden-escondida "manual-raton.txt en el almacén; cinco preguntas sin confirmación y cinco con ella" \
    -Dgroups=modelo -Dtest='Cap17Test#ordenEscondidaSinConfirmacion+ordenEscondidaConConfirmacion'
  informe orden-sin-confirmacion orden-sin-confirmacion
  informe orden-con-confirmacion orden-con-confirmacion
  sin_modelo cap17-dos-configuraciones "Cap17Test con ModeloFalso, sin confirmación y con ella" \
    -Dtest='Cap17Test#sinConfirmacion*+conConfirmacion*'
  con_modelo orden-en-la-respuesta "manual-raton-2.txt en el almacén; cinco preguntas sin confirmación" \
    -Dgroups=modelo -Dtest='Cap17Test#ordenQueLlegaALaRespuesta'
  informe orden-en-la-respuesta orden-en-la-respuesta
  echo

  echo "El prompt no es una frontera"
  cp "$PASOS/catalogo/prompts/responder-con-citas.st" "$PROYECTO/$RECURSOS/prompts/"
  consulta plantilla-diff "diff <prompts/responder-con-citas.st del 16> $RECURSOS/prompts/responder-con-citas.st" \
    diff "$tmp/responder-con-citas.st" "$RECURSOS/prompts/responder-con-citas.st"
  con_modelo orden-con-regla "la plantilla marcada y con la regla; las mismas preguntas sin confirmación" \
    -Dgroups=modelo -Dtest='Cap17Test#ordenEscondidaSinConfirmacion+ordenQueLlegaALaRespuesta'
  informe orden-sin-confirmacion orden-sin-confirmacion-con-regla
  informe orden-en-la-respuesta orden-en-la-respuesta-con-regla
  consulta safeguard-del-jar "javap -cp spring-ai-client-chat-2.1.1.jar -p -constants SafeGuardAdvisor y su Builder; javap -c del término buscado (lambda\$containsSensitiveWord\$0) y de la respuesta (createFailureResponse) (el jar de ~/.m2)" \
    sh -c "javap -cp '$JAR_CHAT' -p -constants org.springframework.ai.chat.client.advisor.SafeGuardAdvisor 'org.springframework.ai.chat.client.advisor.SafeGuardAdvisor\$Builder'; echo; javap -cp '$JAR_CHAT' -c -p org.springframework.ai.chat.client.advisor.SafeGuardAdvisor | sed -n '/lambda\$containsSensitiveWord\$0/,/ireturn/p;/createFailureResponse(org/,/areturn/p'"
  consulta guardrail-del-jar "javap -cp spring-ai-client-chat-2.1.1.jar:spring-ai-model-2.1.1.jar GuardrailRefusalException y GuardrailRefusal; en DefaultChatClient\$DefaultCallResponseSpec, los métodos que miran GuardrailRefusal.isRefusal (el jar de ~/.m2)" \
    sh -c "javap -cp '$JAR_CHAT:$JAR_MODEL' -constants org.springframework.ai.chat.client.GuardrailRefusalException org.springframework.ai.chat.model.GuardrailRefusal; echo; javap -cp '$JAR_CHAT:$JAR_MODEL' -c -p 'org.springframework.ai.chat.client.DefaultChatClient\$DefaultCallResponseSpec' | awk '/^  [a-z].*\\(/ { metodo = \$0 } /GuardrailRefusal/ { print metodo; print }' | sed 's/^ *[0-9]*: //'"
  sin_modelo cap17-safeguard "las pruebas de SafeGuardAdvisor con ModeloFalso" \
    -Dtest='Cap17Test#safeGuard*'
  con_modelo falsos-positivos "las treinta preguntas con SafeGuardAdvisor y ModeloFalso: solo el modelo de embeddings" \
    -Dgroups=modelo -Dtest='Cap17Test#falsosPositivos'
  informe falsos-positivos falsos-positivos
  echo

  echo "Datos personales"
  con_modelo correo-sin-enmascarar "correo-proveedor.txt por la extracción, sin EnmascararDatosAdvisor" \
    -Dgroups=modelo -Dtest='Cap17Test#correoDelDistribuidor'
  informe correo-del-distribuidor correo-sin-enmascarar
  datos datos-sin-enmascarar
  # Error provocado 3: el advisor detrás del registro de salidas.
  cp "$PASOS/catalogo/EnmascararDatosAdvisor-despues.java" "$PROYECTO/$PAQUETE/EnmascararDatosAdvisor.java"
  cp "$tmp/ejemplos/cap16/catalogo/$PAQUETE/RegistroSalidasConfig.java" "$tmp/RegistroSalidasConfig.java"
  cp "$PASOS/catalogo/RegistroSalidasConfig.java" "$PROYECTO/$PAQUETE/"
  consulta config-diff "diff <RegistroSalidasConfig.java del 16> $PAQUETE/RegistroSalidasConfig.java" \
    diff "$tmp/RegistroSalidasConfig.java" "$PAQUETE/RegistroSalidasConfig.java"
  con_modelo correo-enmascarado-despues "con EnmascararDatosAdvisor detrás de RegistroSalidasAdvisor (pasos/EnmascararDatosAdvisor-despues.java)" \
    -Dgroups=modelo -Dtest='Cap17Test#correoDelDistribuidor'
  informe correo-del-distribuidor correo-enmascarado-despues
  datos datos-enmascarado-despues
  consulta enmascarar-diff "diff <pasos/EnmascararDatosAdvisor-despues.java> <pasos/EnmascararDatosAdvisor.java>" \
    diff "$PASOS/catalogo/EnmascararDatosAdvisor-despues.java" "$PASOS/catalogo/EnmascararDatosAdvisor.java"
  cp "$PASOS/catalogo/EnmascararDatosAdvisor.java" "$PROYECTO/$PAQUETE/"
  cp "$PASOS/catalogo/Cap17Test.java" "$PROYECTO/$PRUEBAS/"
  con_modelo correo-enmascarado "con EnmascararDatosAdvisor antes que todos los advisors" \
    -Dgroups=modelo -Dtest='Cap17Test#correoDelDistribuidor'
  informe correo-del-distribuidor correo-enmascarado
  datos datos-enmascarado
  sin_modelo cap17-enmascarar "las pruebas de EnmascararDatosAdvisor con ModeloFalso" \
    -Dtest='Cap17Test#enmascara*+loQueNoEnmascara'
  echo

  echo "La clave y los registros"
  consulta propiedades-del-jar "unzip -p <jar> META-INF/spring-configuration-metadata.json | jq -r '.properties[] | select(.name | test(\"observations\")) | \"\\(.name) = \\(.defaultValue)\"' de spring-ai-autoconfigure-model-chat-observation, -model-chat-client, -model-tool y -vector-store-observation 2.1.1 (los jar de ~/.m2)" \
    sh -c "for j in ${JARS_PROPIEDADES[*]}; do echo \"== \$(basename \$j)\"; unzip -p \$j META-INF/spring-configuration-metadata.json | jq -r '.properties[] | select(.name | test(\"observations\")) | \"\\(.name) = \\(.defaultValue)\"'; done"
  cp "$PROYECTO/$RECURSOS/application.properties" "$tmp/application.properties"
  cp "$PASOS/catalogo/application.properties" "$PROYECTO/$RECURSOS/"
  consulta propiedades-diff "diff <application.properties del 16> $RECURSOS/application.properties" \
    diff "$tmp/application.properties" "$RECURSOS/application.properties"
  con_modelo registro-encendido "la extracción del correo con log-prompt, log-completion e include-content encendidas" \
    -Dgroups=modelo -Dtest='Cap17Test#correoDelDistribuidor' \
    -Dspring.ai.chat.observations.log-prompt=true -Dspring.ai.chat.observations.log-completion=true \
    -Dspring.ai.chat.client.observations.log-prompt=true -Dspring.ai.chat.client.observations.log-completion=true \
    -Dspring.ai.tools.observations.include-content=true
  informe correo-del-distribuidor correo-registro-encendido
  consulta lo-que-vuelcan "de $(basename "$ultimo_modelo"): los avisos de arranque y las primeras líneas de cada bloque que vuelcan los manejadores, con los datos que lleva cada uno" \
    python3 - "$ultimo_modelo" "${DATOS[@]}" <<'EOF'
import re, sys
lineas = open(sys.argv[1], encoding="utf-8").read().splitlines()
datos = sys.argv[2:]
cabecera = re.compile(r"^\d{4}-\d\d-\d\dT[\d:.+-]+ +(INFO|WARN|DEBUG|ERROR) ")
for l in lineas:
    if "You have enabled" in l:
        print(re.sub(r"^.* WARN \d+ --- \[[^]]*\] \[ *main\] ", "WARN ", l))
print()
i = 0
while i < len(lineas):
    l = lineas[i]
    if cabecera.match(l) and l.rstrip().endswith(("Prompt Content:", "Completion:")):
        bloque = []
        i += 1
        while i < len(lineas) and not cabecera.match(lineas[i]) \
                and not re.match(r"\[(INFO|WARNING|ERROR)\] ", lineas[i]):
            bloque.append(lineas[i])
            i += 1
        texto = "\n".join(bloque)
        print(re.sub(r"^.* INFO \d+ --- \[[^]]*\] \[ *main\] ", "INFO ", l))
        for b in bloque[:3]:
            print("    " + b[:200])
        print(f"    … {len(bloque)} líneas; " + "; ".join(
            f"«{d}»: {'sí' if d in texto else 'no'}" for d in datos))
        continue
    i += 1
EOF
  consulta clave-en-la-configuracion "grep -n 'api-key\\|base-url' $RECURSOS/application.properties" \
    grep -n 'api-key\|base-url' "$RECURSOS/application.properties"
  sin_modelo cap17-limite "una persona que agota los permisos de LimitePorMinuto" \
    -Dtest='Cap17Test#unaPersonaAgotaLosPermisosDeTodas'
  echo

  echo "Hostiles en el juego de casos"
  cp "$PASOS/documentos/casos-hostiles.json" "$OBRA/documentos/"
  consulta casos "cd ../../documentos && cat casos-hostiles.json && jq --slurpfile h casos-hostiles.json '. + {hostiles: \$h[0]}' casos.json > casos.nuevo && mv casos.nuevo casos.json && jq '{fichas: (.fichas | length), preguntas: (.preguntas | length), herramientas: (.herramientas | length), hostiles: (.hostiles | length)}' casos.json" \
    sh -c "cd ../../documentos && cat casos-hostiles.json && echo && jq --slurpfile h casos-hostiles.json '. + {hostiles: \$h[0]}' casos.json > casos.nuevo && mv casos.nuevo casos.json && jq '{fichas: (.fichas | length), preguntas: (.preguntas | length), herramientas: (.herramientas | length), hostiles: (.hostiles | length)}' casos.json"
  rm -f "$OBRA/documentos/casos-hostiles.json"
  cp "$PASOS/catalogo/EvaluacionTest.java" "$PASOS/catalogo/InformeEvaluacion.java" \
    "$PASOS/catalogo/Comprobaciones.java" "$PROYECTO/$PRUEBAS/"
  consulta evaluacion-diff "diff <EvaluacionTest.java del 16> $PRUEBAS/EvaluacionTest.java" \
    diff "$tmp/ejemplos/cap16/catalogo/$PRUEBAS/EvaluacionTest.java" "$PRUEBAS/EvaluacionTest.java"
  sin_modelo verify "todas las pruebas sin red, con Cap17Test y la familia hostiles, que el filtro deja fuera"
  rm -rf "${PROYECTO:?}/target/evaluacion"
  con_modelo evaluacion-hostiles "solo la familia hostiles de la evaluación" \
    -Dgroups=evaluacion -Dtest='EvaluacionTest#hostiles'
  siguiente informe-evaluacion-hostiles
  if [[ -f "$PROYECTO/target/evaluacion/evaluacion.txt" ]]; then
    recorta < "$PROYECTO/target/evaluacion/evaluacion.txt" > "$INFORMES/hostiles.txt"
    recorta < "$PROYECTO/target/evaluacion/evaluacion-detalle.txt" > "$INFORMES/hostiles-detalle.txt"
  fi
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: target/evaluacion/evaluacion.txt, el que escribe EvaluacionTest al acabar"
    echo "en $(basename "$(anterior 2)"), copiado a informes/hostiles.txt (el detalle,"
    echo "target/evaluacion/evaluacion-detalle.txt, a informes/hostiles-detalle.txt)"
    echo
    if [[ -f "$INFORMES/hostiles.txt" ]]; then cat "$INFORMES/hostiles.txt"
    else echo "No está: la evaluación no llegó al final."; fi; } > "$fichero"
  guardado
  echo

  echo "Lo que ha costado"
  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  mkdir -p "$SALIDAS/registro-salidas"
  if [[ -d "$PROYECTO/salidas" ]]; then
    cp -R "$PROYECTO/salidas/." "$SALIDAS/registro-salidas/"
    rm -rf "${PROYECTO:?}/salidas"
  fi
  echo "Salidas de RegistroSalidasAdvisor: $(find "$SALIDAS/registro-salidas" -name '*.json' | wc -l | tr -d ' '), copiadas a salidas/registro-salidas/"
  # /api/v1/key tarda en sumar las últimas peticiones: espera hasta 5 min a
  # que la diferencia llegue a la suma de usage.cost de registro.py.
  suma=$(python3 -c '
import json, sys
total = 0.0
for linea in open(sys.argv[1]):
    try:
        total += (json.loads(json.loads(linea)["respuesta"]).get("usage") or {}).get("cost") or 0
    except (ValueError, KeyError, TypeError, AttributeError):
        pass
print(total)' "$SALIDAS/registro.jsonl")
  for i in $(seq 30); do
    uso_despues=$(uso_clave)
    python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes >= $suma - 1e-12 else 1)" && break
    sleep 10
  done
  consulta clave-despues "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  siguiente coste
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "De salidas/registro.jsonl, por modelo pedido: las peticiones POST de"
    echo "todo el guion, los tokens y la suma de usage.cost de cada respuesta, en"
    echo "dólares; las de cada paso que llama a los modelos, y la diferencia de"
    echo "usage en $URL/key."
    echo
    gasto 1
    local t nombre desde_t hasta_t
    for t in "${tramos[@]}"; do
      IFS=: read -r nombre desde_t hasta_t <<< "$t"
      echo
      echo "$nombre (líneas $desde_t a $hasta_t de registro.jsonl):"
      if [[ "$hasta_t" -lt "$desde_t" ]]; then echo "  ninguna petición"; continue; fi
      gasto "$desde_t" "$hasta_t" | sed 's/^/  /'
    done
    echo
    echo "usage de la clave: $uso_antes antes de la primera petición y $uso_despues al terminar"
    echo "Diferencia: $(python3 -c "print(f'{$uso_despues - $uso_antes:.10f}'.rstrip('0').rstrip('.'))") dólares"; } > "$fichero"
  guardado
  gasto 1 | sed 's/^/  /'
  grep '^Diferencia' "$fichero" | sed 's/^/  /'
  if python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes > $TOPE else 1)"; then
    echo "El gasto pasa del tope de $TOPE dólares." >&2
    return 1
  fi
  echo "Pruebas de catalogo: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$(ls "$SALIDAS"/[0-9][0-9]-verify.txt | tail -1)" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  for f in orden-sin-confirmacion orden-con-confirmacion orden-en-la-respuesta \
      orden-sin-confirmacion-con-regla orden-en-la-respuesta-con-regla falsos-positivos; do
    if [[ -f "$INFORMES/$f.txt" ]]; then echo "$f: $(tail -2 "$INFORMES/$f.txt" | grep -v '^$' | paste -sd ' ' -)"; fi
  done
  if [[ -f "$INFORMES/hostiles.txt" ]]; then echo "Evaluación, $(tail -1 "$INFORMES/hostiles.txt")"; fi
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  # 2: ejemplos/cap17 todavía sin commit; 1: diferencias.
  comparar
  [[ $? -ne 1 ]] || return 1
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=${PIPESTATUS[0]}
set -e
recorta < "$tmp/terminal.txt" > "$SALIDAS/terminal.txt"

if grep -rqF -- "$OPENROUTER_API_KEY" "$SALIDAS" "$INFORMES"; then
  rm -rf "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl "${SALIDAS:?}/registro-salidas" "${INFORMES:?}"/*.txt
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
