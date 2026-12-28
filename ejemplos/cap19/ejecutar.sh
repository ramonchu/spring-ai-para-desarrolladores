#!/usr/bin/env bash
# ejemplos/cap19/ejecutar.sh — los pasos del capítulo 19 en el orden del
# texto: la imagen (el Dockerfile del 18, ya multietapa, frente al de las
# dos imágenes de Temurin por su huella, a qué huella apuntan hoy sus
# etiquetas, docker build con los documentos por un contexto aparte, el
# tamaño, docker history, y la clave falsa en un ENV del Dockerfile,
# encontrada con docker history); Compose con la clave fuera (el
# compose.yaml del 18 frente al de producción, application.properties sin
# server.address, el perfil despliegue con configtree:, la imagen otra vez
# con docker compose build, el recorte del salto de línea final en el jar,
# los secretos sacados de variables del entorno (environment:, con uid y
# mode) vistos con docker compose config, la clave falsa en environment: vista con
# docker inspect, docker compose up desde cero, el entorno del contenedor,
# /run/secrets, el registro del arranque con la ingesta, las filas del
# almacén, una pregunta con su cita, un alta confirmada y los productos);
# salud y límites (/actuator/health con sus grupos, un HealthIndicator que
# llama al modelo frente al proveedor falso del 5, que responde siempre 429,
# la misma salud sin él (con las mismas capas de imagen que antes), una
# petición con el proveedor caído, lo que no publica Actuator, los valores
# por defecto de show-values en el jar y el enmascarado de env); un perfil
# por modelo y por proveedor (el modelo por configuración con docker compose
# config, la ingesta otra vez al arrancar, con la salud segundo a segundo, y
# dos réplicas con la ingesta al arrancar a la vez, con cuándo llegó cada
# petición de embeddings); en kind (el chart de Docker y Kubernetes con
# pgvector y la clave en el Secret, helm install, las sondas, el sistema de
# ficheros de solo lectura, la misma secuencia y las dos comparadas); lo que
# ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, javap, unzip, lsof, openssl, Docker con Compose y Buildx (el
# contexto activo; con colima, el suyo), kind, kubectl y Helm, red
# y la clave de la API en OPENROUTER_API_KEY. El modelo de chat,
# nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el límite
# diario de peticiones (unas 15 en este guion: una pregunta y un alta en
# Compose y otra vez en kind; salidas/NN-coste.txt da las que fueron) y en
# el de 20 por minuto. Antes de la primera, el guion lee en /api/v1/key las
# que quedan hoy y se para si son menos de CUPO (por defecto 30). El de
# embeddings, intfloat/multilingual-e5-large, es de pago: lo llaman cada
# ingesta al arrancar (33 fragmentos; cinco veces: el primer arranque, el
# segundo, las dos réplicas y kind) y cada pregunta. La clave real no se
# escribe en ningún fichero ni en ninguna salida: Compose la lee de la
# variable OPENROUTER_API_KEY (un secreto con origen environment:) y la
# monta en /run/secrets solo para el usuario 1001; la contraseña de la
# base, igual, de DB_PASSWORD, que el guion saca de openssl rand. En kind
# va en el Secret del clúster, creado desde las dos variables por la
# entrada de kubectl, que se borra con él. Los errores que la ponen en una
# capa o en environment: usan una falsa (CLAVE_FALSA). Al terminar, el
# guion busca la real en salidas/ y, si estuviera, las borra todas.
#
# Imágenes: las fijadas por su huella tienen que estar ya en Docker (con
# docker pull): pgvector/pgvector:1.0.0-pg18@sha256:63e9cea0…,
# testcontainers/ryuk@sha256:7c1a8a9a… y kindest/node@sha256:a1ed56cf…. Las
# dos de Temurin (…-jdk@sha256:a3004be8… y …-jre@sha256:daac5882…) las baja
# el guion con docker pull antes de medir el tamaño, porque con el almacén
# de containerd la base no sale con su nombre en docker image ls, y las
# borra al terminar si no estaban. Testcontainers pide
# testcontainers/ryuk:0.14.0 por su etiqueta, y la etiqueta se queda (con
# containerd, borrarla borra también la imagen fijada); el guion dice si
# apunta a la huella fijada. El guion construye catalogo:0.5 y
# catalogo:clave y las borra al terminar; se para si ya existen. La caché
# de BuildKit de esta máquina se queda: la de capas, con la que los pasos
# que no cambian salen CACHED en las salidas guardadas (y la construcción
# tarda segundos), y la de Maven (--mount=type=cache). La primera vez, la
# etapa de compilación baja las dependencias de Maven Central y tarda más.
#
# Docker y Kubernetes: el guion se para si ya hay contenedores, volúmenes o
# redes del proyecto de Compose catalogo (el name: de compose.yaml) o un
# clúster de kind llamado CLUSTER (por defecto catalogo-cap19), porque los
# borra al terminar. kind escribe su configuración en OBRA/kubeconfig
# (KUBECONFIG, también para kubectl y Helm): ningún otro contexto de
# kubectl se usa ni se toca. Los contenedores de Testcontainers los borra
# Ryuk. ~/.testcontainers.properties de esta máquina apaga Ryuk; el guion
# lo enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector,
# y con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap19 del
# repositorio, que se borra y se crea de nuevo) desde ejemplos/cap18/catalogo
# del commit REF (por defecto HEAD), sacado con git archive: el estado en
# que lo deja el capítulo 18, no el árbol de trabajo. Va a
# OBRA/cap19/catalogo, con el chart/ de
# ejemplos/partida-docker-kubernetes/catalogo (la partida de Docker y
# Kubernetes para desarrolladores) del mismo commit, y ejemplos/documentos
# a OBRA/documentos (../../documentos desde catalogo). Sobre esa copia
# aplica los pasos con las órdenes del texto (docker build, docker compose,
# curl, kind, kubectl, helm, ./mvnw verify) y con los ficheros de
# pasos/catalogo, en este orden: Dockerfile y .dockerignore;
# Dockerfile-clave, que se borra después; compose.yaml, .gitignore,
# application.properties, application-despliegue.properties y
# Cap19Test.java; compose-clave-en-el-entorno.yaml, que se borra después;
# ModeloHealthIndicator.java y compose-proveedor-falso.yaml, que se borran
# después; compose-dos-replicas.yaml, que se borra después; y los tres del
# chart (templates/deployment.yaml, values.yaml y values-kind.yaml). Los
# ficheros sin sufijo son los finales. No lee ni escribe
# ejemplos/cap19/catalogo. Al final compara OBRA/cap19/catalogo con
# ejemplos/cap19/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Si hay diferencias, el guion
# sale con 1; si ejemplos/cap19 todavía no está en REF, lo dice y sigue. Ni
# Maven ni la construcción
# de la imagen rehacen ningún bloqueo de dependencias: las versiones son
# las de pom.xml.
#
# catalogo se publica en 127.0.0.1:PUERTO de tu máquina (por defecto 8080,
# el PUERTO de compose.yaml) y, en kind, con kubectl port-forward en
# 127.0.0.1:PUERTO_KIND (por defecto 18080); el guion se para si alguno está
# ocupado. Las llamadas al proveedor pasan por registro.py, en 127.0.0.1 de
# tu máquina, que los contenedores alcanzan como host.docker.internal: en
# Compose, por PROVEEDOR_URL (la variable de compose.yaml), y en kind, por
# un fichero de valores del guion que añade PROVEEDOR_URL al env: de
# values-kind.yaml. registro.py las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y no sea intfloat/multilingual-e5-large, y guarda cada petición y su
# respuesta, sin la cabecera Authorization, en salidas/registro.jsonl. Antes
# de la primera petición y al final lee el uso de la clave en /api/v1/key, y
# sale con error si ha subido más de TOPE dólares (por defecto 1, el límite
# que tiene además la propia clave del libro). El proveedor falso del 5
# (ProveedorFalso.java, de src/test del proyecto) escucha en
# 127.0.0.1:PUERTO_FALSO (por defecto 18931) y responde siempre 429;
# catalogo lo alcanza también como host.docker.internal
# (compose-proveedor-falso.yaml). Las dos variables de Actuator de los pasos
# del enmascarado (MANAGEMENT_ENDPOINTS_WEB_EXPOSURE_INCLUDE y
# MANAGEMENT_ENDPOINT_ENV_SHOW_VALUES) van en un fichero de Compose de más,
# del guion, en una carpeta temporal.
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber; en los que llaman a catalogo, cada petición que vio registro.py
# mientras tanto, con su duración y sus tokens) y la salida real; las
# construcciones, los registros de catalogo y ./mvnw verify, además, en
# NN-nombre-recortada.txt (la cabecera de cada recorte dice qué quita).
# Las rutas de OBRA se cambian por «…», la carpeta personal por «~» y el
# usuario de la máquina por «…». Lo que escribe en la terminal queda en
# salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap19}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
PUERTO_KIND=${PUERTO_KIND:-18080}
PUERTO_FALSO=${PUERTO_FALSO:-18931}
CLUSTER=${CLUSTER:-catalogo-cap19}
TOPE=${TOPE:-1}
CUPO=${CUPO:-30}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
SEGUNDO=particle-ai/particle-1:free
EMBEDDINGS=intfloat/multilingual-e5-large
# Una clave con la forma de las de OpenRouter, que no es de nadie: la de
# los errores que la dejan en una capa o en el entorno del contenedor.
CLAVE_FALSA=sk-or-v1-falsa-0000000000000000000000000000000000000000000000000000000000
JDK=eclipse-temurin@sha256:a3004be8af9de358fb952d3535a3c3475d16d32430b9dff29f91a6fb8f9c8677
JRE=eclipse-temurin@sha256:daac5882d913911e9e6a8636545b89fa774963a97a2f18f57825d288246ff15a
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
NODO=kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5
IMAGEN=catalogo:0.5
IMAGEN_CLAVE=catalogo:clave
M2=$HOME/.m2/repository/org/springframework/boot
JAR_BOOT=$M2/spring-boot/4.2.1/spring-boot-4.2.1.jar
JAR_ACTUATOR=$M2/spring-boot-actuator-autoconfigure/4.2.1/spring-boot-actuator-autoconfigure-4.2.1.jar
JAR_HEALTH=$M2/spring-boot-health/4.2.1/spring-boot-health-4.2.1.jar
PASOS=$CARPETA/pasos/catalogo
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/cap19/catalogo
DOCUMENTOS=$OBRA/documentos
PAQUETE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
FALSO=$PRUEBAS/ProveedorFalso.java
USUARIO_TIENDA=lucia.ferrer
WEBCAM="Da de alta la webcam de este correo si no existe ya:"
PROYECTO_COMPOSE=catalogo
CONTENEDOR=catalogo-catalogo-1
NS=catalogo
KUBECONFIG=$OBRA/kubeconfig
export KUBECONFIG
FILAS="SELECT count(*) AS filas, count(DISTINCT id) AS identificadores FROM vector_store"
recorta() {  # las rutas y el usuario de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap19|g" \
    -e "s|${tmp:-//}/ejemplos/|<$REF>:ejemplos/|g" -e "s|${tmp:-//}/|<tmp>/|g" \
    -e "s|$HOME|~|g" -e "s| by $USER in | by … in |g" -e "s| $USER  *staff | …  staff |g"
}

# comparar: OBRA/cap19/catalogo frente al de ejemplos del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "${REF}:ejemplos/cap19/catalogo" 2>/dev/null; then
    echo "ejemplos/cap19/catalogo no está en ${REF}: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 2
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap19/catalogo | tar -x -C "$tmp"
  arbol=$(git -C "$REPO" rev-parse "${REF}:ejemplos/cap19/catalogo")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo
    echo "Orden: diff -r --exclude=target --exclude=salidas <ejemplos/cap19/catalogo de $REF> …/cap19/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse ${REF}:ejemplos/cap19/catalogo)"
    if diff -r --exclude=target --exclude=salidas \
        "$tmp/ejemplos/cap19/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    rm -rf "${tmp:?}"
    echo "Comparación con ejemplos/cap19/catalogo de ${REF}: sin diferencias."
  else
    rm -rf "${tmp:?}"
    echo "Comparación con ejemplos/cap19/catalogo de ${REF}: hay diferencias (salidas/final-diff.txt)."
    return 1
  fi
}

if [[ "${1-}" == comparar ]]; then
  # El resultado va también al final de salidas/terminal.txt, que si no se
  # quedaría con el aviso de la ejecución anterior («no está en HEAD»).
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
for programa in git curl jq python3 java javap unzip lsof openssl docker kind kubectl helm; do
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
for ruta in ejemplos/cap18/catalogo/pom.xml ejemplos/documentos/casos.json \
    ejemplos/partida-docker-kubernetes/catalogo/chart/Chart.yaml; do
  if ! git -C "$REPO" cat-file -e "${REF}:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
for fichero in "$JAR_BOOT" "$JAR_ACTUATOR" "$JAR_HEALTH"; do
  [[ -f "$fichero" ]] || { echo "Falta $fichero: lo descarga ./mvnw verify en este capítulo." >&2; exit 1; }
done
for p in "$PUERTO" "$PUERTO_KIND" "$PUERTO_FALSO"; do
  if lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "El puerto $p está ocupado: lanza el guion con PUERTO, PUERTO_KIND o PUERTO_FALSO libres." >&2
    exit 1
  fi
done
for imagen in "$PGVECTOR" "$RYUK" "$NODO"; do
  docker image inspect "$imagen" >/dev/null 2>&1 ||
    { echo "Falta la imagen $imagen: descárgala con docker pull." >&2; exit 1; }
done
for imagen in "$IMAGEN" "$IMAGEN_CLAVE"; do
  if docker image inspect "$imagen" >/dev/null 2>&1; then
    echo "Ya hay una imagen $imagen: no es de este guion, y la borraría al terminar." >&2
    exit 1
  fi
done
if [[ -n "$(docker ps -aq --filter "label=com.docker.compose.project=$PROYECTO_COMPOSE")" ]] ||
   [[ -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$PROYECTO_COMPOSE")" ]] ||
   [[ -n "$(docker network ls -q --filter "label=com.docker.compose.project=$PROYECTO_COMPOSE")" ]]; then
  echo "Ya hay contenedores, volúmenes o redes del proyecto de Compose $PROYECTO_COMPOSE:" >&2
  echo "no son de este guion, y los borraría al terminar." >&2
  exit 1
fi
if kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
  echo "Ya hay un clúster de kind $CLUSTER: no es de este guion, y lo borraría al terminar." >&2
  exit 1
fi
habia_ryuk=$(docker image inspect testcontainers/ryuk:0.14.0 >/dev/null 2>&1 && echo sí || echo no)
habia_jdk=$(docker image inspect "$JDK" >/dev/null 2>&1 && echo sí || echo no)
habia_jre=$(docker image inspect "$JRE" >/dev/null 2>&1 && echo sí || echo no)
CONTEXTO=$(docker context show)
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
falso=""
reenvio=""
parar_procesos() {  # registro.py, el proveedor falso y kubectl port-forward
  local p
  for p in "$registro" "$falso" "$reenvio"; do
    if [[ -n "$p" ]]; then kill -TERM -- -"$p" 2>/dev/null || true; fi
  done
}
limpiar() {  # lo que deja el guion en Docker y en kind
  local i
  docker compose -p "$PROYECTO_COMPOSE" down -v --remove-orphans >/dev/null 2>&1 || true
  if kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
    kind delete cluster --name "$CLUSTER" --kubeconfig "$KUBECONFIG" >/dev/null 2>&1 || true
  fi
  docker image rm "$IMAGEN" "$IMAGEN_CLAVE" >/dev/null 2>&1 || true
  [[ "$habia_jdk" == sí ]] || docker image rm "$JDK" >/dev/null 2>&1 || true
  [[ "$habia_jre" == sí ]] || docker image rm "$JRE" >/dev/null 2>&1 || true
  rm -rf "${KUBECONFIG:?}"
  # Ryuk se borra solo unos segundos después de que acabe Maven.
  for i in $(seq 30); do
    [[ -z "$(docker ps -aq --filter label=org.testcontainers=true)" ]] && break
    sleep 2
  done
}
trap 'parar_procesos; limpiar; rm -rf "${tmp:?}"' EXIT
mkdir -p "$SALIDAS"
rm -f "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl
rm -rf "${OBRA:?}"
mkdir -p "$OBRA/cap19"
n=0
tramos=()

curl -s "$URL/models" -o "$tmp/lista.json"
fechado_de() {
  jq -r --arg m "$1" '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' \
    "$tmp/lista.json" | sed -n 1p
}
hoy=$(fechado_de "$MODELO")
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

guardado() { printf '%-34s guardado\n' "$(basename "$fichero" .txt)"; }

lineas_registro() { wc -l < "$SALIDAS/registro.jsonl" | tr -d ' '; }

segundos() {  # segundos <s con punto>: con un decimal y coma
  awk -v x="$1" 'BEGIN { printf "%.1f", x }' | tr . ,
}

# vio <desde>: las peticiones que vio registro.py desde la línea <desde>.
vio() {
  local hasta
  hasta=$(lineas_registro)
  echo "Peticiones que vio registro.py: $((hasta - $1 + 1))"
  if [[ "$hasta" -ge "$1" ]]; then
    python3 "$CARPETA/medir.py" vistas "$SALIDAS/registro.jsonl" "$1:$hasta" | sed 's/^/  /'
  fi
}

# paso <nombre> <orden en texto> <orden…>: la ejecuta en el proyecto y
# guarda su salida (también la de error) con la cabecera, el código y, con
# PASO_TIEMPO, la duración; con PASO_VIO, lo que vio registro.py.
paso() {
  local nombre=$1 orden=$2 codigo inicio duracion antes
  shift 2
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  inicio=$(date +%s)
  set +e
  (cd "$PROYECTO" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  duracion=$(($(date +%s) - inicio))
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "Código de salida: $codigo"
    if [[ -n "${PASO_TIEMPO:-}" ]]; then echo "Duración (date +%s, antes y después): $duracion s"; fi
    if [[ -n "${PASO_VIO:-}" ]]; then vio "$antes"; fi
    echo
    tr -d '\r' < "$tmp/salida" | sed $'s/\033\\[[0-9;]*m//g'
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  ultimo_codigo=$codigo
  return 0
}

consulta() { paso "$@"; }

diferencia() {  # diferencia <nombre> <antes> <después> <orden del texto>
  paso "$1" "$4" diff "$2" "$3"
}

# sin_fecha: una línea del registro de Spring Boot sin la fecha, el proceso
# ni el hilo, con el nivel delante; sin las de la pila de llamadas que
# empiezan por «at », cortada a 240 caracteres.
sin_fecha() {
  grep -v -E '^[[:space:]]+at |^[[:space:]]+\.\.\. [0-9]+ (more|common frames omitted)$|^$' |
    sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+(Z|[+-][0-9:]+) +([A-Z]+) [0-9]+ --- \[[^]]*\] \[[^]]*\] /\2 /' |
    cut -c1-240 || true
}

# recorte_registro <nombre>: el recorte del registro del paso anterior.
recorte_registro() {
  local completo=$fichero
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): el registro de Spring Boot sin la"
    echo "cabecera del paso, sin la fecha, el proceso ni el hilo de cada línea,"
    echo "sin el dibujo de arranque y sin las líneas de la pila de llamadas que"
    echo "empiezan por «at », cortadas a 240 caracteres."
    echo
    sed '1,/^$/d' "$completo" | sed '/^  \.   ____/,/:: Spring Boot ::/d' | sin_fecha; } > "$fichero"
  guardado
}

# recorte_construccion <nombre>: el recorte de la construcción del paso
# anterior.
recorte_construccion() {
  local completo=$fichero
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): de la salida de BuildKit"
    echo "(--progress=plain), la línea de cada paso del Dockerfile, si salió de"
    echo "la caché (CACHED), los avisos (WARN y warning), el resultado de Maven"
    echo "(BUILD) y la etiqueta, sin la cabecera del paso."
    echo
    sed '1,/^$/d' "$completo" | grep -E '^#[0-9]+ \[[^]]+\] |CACHED$|WARN|[Ww]arning|BUILD (SUCCESS|FAILURE)|naming to|^ERROR|ERROR:' |
      grep -v -E '^#[0-9]+ \[internal\] load (build definition|\.dockerignore)' |
      sed -E 's/^#[0-9]+ [0-9.]+ /    /' | awk '!visto[$0]++' | cut -c1-240 || true; } > "$fichero"
  guardado
}

# http <nombre> <orden del texto> <argumentos de curl…>: una petición a
# catalogo con curl, con el código HTTP, el tiempo de curl, lo que vio
# registro.py y el cuerpo (con jq si es JSON). Deja el cuerpo en
# $tmp/cuerpo y el código en codigo_http.
http() {
  local nombre=$1 orden=$2 antes medida
  shift 2
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/cuerpo"
  medida=$(curl -s --max-time 900 -o "$tmp/cuerpo" -w '%{http_code} %{time_total}' "$@") || true
  codigo_http=${medida% *}
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "Respuesta de catalogo: HTTP $codigo_http, en $(segundos "${medida#* }") s (time_total de curl)"
    vio "$antes"
    echo
    if [[ -f "$tmp/cuerpo" ]]; then
      jq . "$tmp/cuerpo" 2>/dev/null || { cat "$tmp/cuerpo"; echo; }
    fi
  } | recorta > "$fichero"
  printf '%-34s %s %5s s\n' "$(basename "$fichero" .txt)" "$codigo_http" "$(segundos "${medida#* }")"
}

# guardar <carpeta> <nombre>: el cuerpo y el código de la última petición.
guardar() {
  mkdir -p "$1"
  cp "$tmp/cuerpo" "$1/$2.json" 2>/dev/null || : > "$1/$2.json"
  echo "$codigo_http" > "$1/$2.codigo"
}

# secuencia <prefijo> <base> <carpeta> <cómo ver las filas…>: la de la
# introducción contra catalogo en <base>: las filas del almacén, una
# pregunta con su cita, un alta, su confirmación y los productos. Guarda lo
# que se compara en <carpeta>. Apunta su tramo de registro.jsonl.
secuencia() {
  local prefijo=$1 base=$2 carpeta=$3 desde id pregunta
  shift 3
  mkdir -p "$carpeta"
  desde=$(($(lineas_registro) + 1))
  consulta "$prefijo-filas" "${FILAS_ORDEN}" "$@"
  sed '1,/^$/d' "$fichero" | awk '/^ *[0-9]+ *\| *[0-9]+ *$/ { gsub(/ /, ""); split($0, c, "|"); print c[1]; exit }' \
    > "$carpeta/filas.txt"
  pregunta=$(jq -r '.preguntas[0].pregunta' "$DOCUMENTOS/casos.json")
  http "$prefijo-pregunta" "curl -s -G $base/asistente/documentos --data-urlencode 'pregunta=$pregunta' | jq" \
    -G "$base/asistente/documentos" --data-urlencode "pregunta=$pregunta"
  guardar "$carpeta" pregunta
  { echo "$WEBCAM"; echo; cat "$DOCUMENTOS/correos/01-webcam.txt"; } > "$tmp/peticion"
  http "$prefijo-alta" "{ echo '$WEBCAM'; echo; cat ../../documentos/correos/01-webcam.txt; } | curl -s $base/asistente/peticiones -H 'Content-Type: text/plain;charset=UTF-8' -H 'X-Usuario: $USUARIO_TIENDA' --data-binary @- | jq" \
    "$base/asistente/peticiones" -H 'Content-Type: text/plain;charset=UTF-8' \
    -H "X-Usuario: $USUARIO_TIENDA" --data-binary @"$tmp/peticion"
  guardar "$carpeta" alta
  id=$(jq -r '[.partes[]? | select(.categoria == "alta") | .resultado.alta.id? // empty] | first // empty' \
    "$tmp/cuerpo" 2>/dev/null || true)
  id=${id:-00000000-0000-0000-0000-000000000000}
  http "$prefijo-confirmar" "curl -s -X POST $base/asistente/confirmaciones/$id -H 'Content-Type: application/json' -d '{\"decision\": \"confirmar\"}' | jq" \
    -X POST "$base/asistente/confirmaciones/$id" -H 'Content-Type: application/json' \
    -d '{"decision": "confirmar"}'
  guardar "$carpeta" confirmar
  http "$prefijo-productos" "curl -s $base/productos | jq" "$base/productos"
  guardar "$carpeta" productos
  tramos+=("$prefijo:$desde:$(lineas_registro)")
}

# compose <nombre> <qué> <argumentos de docker compose…>: docker compose en
# el proyecto, con su duración; la cabecera da las variables que lee
# compose.yaml.
compose() {
  local nombre=$1 que=$2
  shift 2
  PASO_TIEMPO=si PASO_VIO=${COMPOSE_VIO:-} paso "$nombre" \
    "docker compose $* (PUERTO=$PUERTO, PROVEEDOR_URL=$PROVEEDOR_URL: registro.py, que reenvía a $URL; $que)" \
    docker compose "$@"
}

# registro_catalogo <nombre> <servicio o contenedor…>: docker compose logs
# del servicio, con su recorte.
registro_catalogo() {
  local nombre=$1
  shift
  paso "$nombre" "docker compose logs --no-log-prefix $*" docker compose logs --no-log-prefix "$@"
  recorte_registro "$nombre"
}

# salud_al_arrancar <nombre> <qué>: docker compose up -d y, cada medio
# segundo, el código de /actuator/health, de /readiness y de /liveness, con
# los segundos desde que se lanzó; una línea cada vez que cambia alguno,
# hasta que los tres dan 200 o pasan 240 s.
salud_al_arrancar() {
  local nombre=$1 que=$2 inicio ahora antes="" salud listo vivo linea i
  siguiente "$nombre"
  inicio=$(python3 -c 'import time; print(time.time())')
  (cd "$PROYECTO" && docker compose up -d) > "$tmp/salida" 2>&1
  : > "$tmp/salud"
  for i in $(seq 480); do
    salud=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "localhost:$PUERTO/actuator/health" || true)
    listo=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "localhost:$PUERTO/actuator/health/readiness" || true)
    vivo=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "localhost:$PUERTO/actuator/health/liveness" || true)
    linea="/actuator/health $salud · /readiness $listo · /liveness $vivo"
    if [[ "$linea" != "$antes" ]]; then
      ahora=$(python3 -c "import time; print(f'{time.time() - $inicio:.1f}'.replace('.', ','))")
      echo "$ahora s  $linea" >> "$tmp/salud"
      antes=$linea
    fi
    [[ "$salud$listo$vivo" == 200200200 ]] && break
    sleep 0.5
  done
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: docker compose up -d (PUERTO=$PUERTO, PROVEEDOR_URL=$PROVEEDOR_URL; $que) y, cada medio segundo,"
    echo "curl -s -o /dev/null -w '%{http_code}' localhost:$PUERTO/actuator/health, /actuator/health/readiness"
    echo "y /actuator/health/liveness: una línea cada vez que cambia alguno (000: sin conexión), con los"
    echo "segundos desde docker compose up -d, hasta que los tres dan 200 o pasan 240 s"
    echo
    tr -d '\r' < "$tmp/salida"
    echo
    cat "$tmp/salud"
  } | recorta > "$fichero"
  guardado
}

# corte <fichero>: Surefire, Testcontainers, cada fallo y el resultado de
# Maven, cortadas a 240 caracteres.
corte() {
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time|Failures:|Errors:)|^\[ERROR\] +[A-Za-z0-9.]+Test[.#:]|^\[ERROR\] com\.ejemplo\.|Ryuk started|Creating container for image|Container is started|^Caused by: |AssertionFailedError|AssertionError' "$1" |
    sed -E 's/^[0-9T:.+-]+ +INFO [0-9]+ --- \[[^]]*\] \[ *main\] /    /' | cut -c1-240 || true
}

verify() {  # verify <nombre> <qué>: ./mvnw verify sin modelo ni clave
  local nombre=$1 que=$2 completo
  PASO_TIEMPO=si paso "$nombre" "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $que)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL -u PUERTO \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify
  completo=$fichero
  ultimo_verify=$fichero
  siguiente "$nombre-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso),"
    echo "las de cada fallo y el resultado de Maven, cortadas a 240 caracteres."
    echo; corte "$completo"; } > "$fichero"
  guardado
}

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}

# falso_arrancar <respuesta…>: el proveedor falso del 5, en segundo plano.
falso_arrancar() {
  local i
  set -m
  (cd "$PROYECTO" && exec java "$FALSO" "$PUERTO_FALSO" "$@") > "$tmp/falso.log" 2>&1 &
  falso=$!
  set +m
  for i in $(seq 60); do
    grep -q '^Proveedor falso en ' "$tmp/falso.log" && return 0
    kill -0 "$falso" 2>/dev/null || { cat "$tmp/falso.log" >&2; return 1; }
    sleep 1
  done
  echo "El proveedor falso no ha arrancado en 60 s." >&2
  return 1
}

# falso_visto <nombre> <desde>: lo que apuntó el proveedor falso desde la
# línea <desde> de su registro.
falso_visto() {
  local desde=$2
  siguiente "$1"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Lo que apuntó el proveedor falso (java $FALSO $PUERTO_FALSO 429) desde la línea $desde"
    echo "de su salida: los segundos desde la primera petición que recibió, la petición y lo que"
    echo "respondió."
    echo
    tail -n +"$desde" "$tmp/falso.log"; } | recorta > "$fichero"
  guardado
}

principal() {
  set -e
  trap 'parar_procesos; limpiar' EXIT
  echo "Pasos del capítulo 19 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version); $(docker buildx version | cut -d' ' -f1-2)"
  echo "kind $(kind version | cut -d' ' -f2); kubectl $(kubectl version --client -o json | jq -r .clientVersion.gitVersion); Helm $(helm version --short)"
  echo "Contexto de Docker: $CONTEXTO ($DOCKER_HOST); KUBECONFIG: $KUBECONFIG"
  echo "catalogo de partida: ejemplos/cap18/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Peticiones gratuitas que quedan hoy, según $URL/key: $restantes (el guion pide $CUPO)"
  echo "Antes del guion: testcontainers/ryuk:0.14.0 $habia_ryuk; $JDK $habia_jdk; $JRE $habia_jre"
  echo
  local uso_antes uso_despues registro_puerto i suma desde
  uso_antes=$(uso_clave)

  registro_puerto=$((18000 + RANDOM % 900 + 100))
  while [[ "$registro_puerto" == "$PUERTO_FALSO" ]]; do registro_puerto=$((registro_puerto + 1)); done
  : > "$SALIDAS/registro.jsonl"
  set -m
  python3 "$CARPETA/registro.py" "$registro_puerto" "$SALIDAS/registro.jsonl" > /dev/null 2>&1 &
  registro=$!
  set +m
  sleep 1
  # Lo que lee compose.yaml: el puerto publicado y la dirección del proveedor.
  PROVEEDOR_URL="http://host.docker.internal:$registro_puerto/api/v1"
  export PUERTO PROVEEDOR_URL PUERTO_FALSO

  echo "El catalogo del capítulo 18"
  git -C "$REPO" archive "$REF" ejemplos/cap18/catalogo ejemplos/documentos \
    ejemplos/partida-docker-kubernetes/catalogo/chart | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap18/catalogo" "$OBRA/cap19/"
  cp -R "$tmp/ejemplos/partida-docker-kubernetes/catalogo/chart" "$PROYECTO/"
  cp -R "$tmp/ejemplos/documentos" "$OBRA/"
  DEL18=$tmp/ejemplos/cap18/catalogo
  CHART=$tmp/ejemplos/partida-docker-kubernetes/catalogo/chart
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap18/catalogo ejemplos/documentos ejemplos/partida-docker-kubernetes/catalogo/chart,"
    echo "copiados a cap19/catalogo/, cap19/catalogo/chart/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap19/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap19/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  echo

  echo "La imagen"
  cp "$PASOS/Dockerfile" "$PASOS/.dockerignore" "$PROYECTO/"
  diferencia dockerfile-diff "$DEL18/Dockerfile" Dockerfile "diff <Dockerfile del 18> Dockerfile"
  diferencia dockerignore-diff "$DEL18/.dockerignore" .dockerignore "diff <.dockerignore del 18> .dockerignore"
  consulta etiquetas-de-hoy "docker buildx imagetools inspect eclipse-temurin:25-jdk; docker buildx imagetools inspect eclipse-temurin:25-jre (las tres primeras líneas de cada una: a qué huella apunta hoy la etiqueta)" \
    sh -c 'for e in eclipse-temurin:25-jdk eclipse-temurin:25-jre; do docker buildx imagetools inspect "$e" | sed -n 1,3p; echo; done'
  PASO_TIEMPO=si consulta bajar-bases "docker pull $JDK; docker pull $JRE (para medir el tamaño: con el almacén de containerd, la base fijada por su huella no sale con su nombre en docker image ls)" \
    sh -c "docker pull '$JDK' && docker pull '$JRE'"
  PASO_TIEMPO=si consulta construir "docker build --progress=plain --build-context documentos=../../documentos -t $IMAGEN ." \
    docker build --progress=plain --build-context documentos=../../documentos -t "$IMAGEN" .
  recorte_construccion construir
  consulta tamano "docker image ls $IMAGEN; docker image ls eclipse-temurin" \
    sh -c "docker image ls '$IMAGEN'; echo; docker image ls eclipse-temurin"
  consulta historia "docker history $IMAGEN" docker history "$IMAGEN"
  # Error provocado 1, primera mitad: la clave en un ENV del Dockerfile.
  cp "$PASOS/Dockerfile-clave" "$PROYECTO/"
  diferencia dockerfile-clave-diff Dockerfile Dockerfile-clave "diff Dockerfile Dockerfile-clave"
  PASO_TIEMPO=si consulta construir-clave "docker build --progress=plain --build-context documentos=../../documentos --build-arg OPENROUTER_API_KEY=$CLAVE_FALSA -f Dockerfile-clave -t $IMAGEN_CLAVE . (la clave falsa)" \
    docker build --progress=plain --build-context documentos=../../documentos \
      --build-arg "OPENROUTER_API_KEY=$CLAVE_FALSA" -f Dockerfile-clave -t "$IMAGEN_CLAVE" .
  recorte_construccion construir-clave
  consulta historia-clave "docker history --no-trunc --format '{{.CreatedBy}}' $IMAGEN_CLAVE | grep OPENROUTER_API_KEY" \
    sh -c "docker history --no-trunc --format '{{.CreatedBy}}' '$IMAGEN_CLAVE' | grep OPENROUTER_API_KEY"
  consulta inspect-imagen-clave "docker image inspect $IMAGEN_CLAVE --format '{{json .Config.Env}}' | jq" \
    sh -c "docker image inspect '$IMAGEN_CLAVE' --format '{{json .Config.Env}}' | jq"
  consulta borrar-clave "docker image rm $IMAGEN_CLAVE; rm Dockerfile-clave" \
    sh -c "docker image rm '$IMAGEN_CLAVE' && rm Dockerfile-clave"
  echo

  echo "Compose con la clave fuera"
  cp "$PASOS/compose.yaml" "$PASOS/.gitignore" "$PROYECTO/"
  cp "$PASOS/application.properties" "$PASOS/application-despliegue.properties" "$PROYECTO/$RECURSOS/"
  cp "$PASOS/Cap19Test.java" "$PROYECTO/$PRUEBAS/"
  diferencia compose-diff "$DEL18/compose.yaml" compose.yaml "diff <compose.yaml del 18> compose.yaml"
  diferencia propiedades-diff "$DEL18/$RECURSOS/application.properties" "$RECURSOS/application.properties" \
    "diff <application.properties del 18> $RECURSOS/application.properties"
  consulta perfil-despliegue "cat $RECURSOS/application-despliegue.properties" \
    cat "$RECURSOS/application-despliegue.properties"
  # La imagen otra vez, con el perfil: ahora con el build: de compose.yaml.
  PASO_TIEMPO=si consulta construir-con-compose "docker compose --progress=plain build catalogo" \
    docker compose --progress=plain build catalogo
  recorte_construccion construir-con-compose
  docker image inspect "$IMAGEN" --format '{{json .RootFS.Layers}}' | jq -r '.[]' > "$tmp/capas"
  consulta configtree-del-jar "javap -cp spring-boot-4.2.1.jar -c org.springframework.boot.context.config.ConfigTreeConfigDataLoader | grep 'ConfigTreePropertySource\$Option\.' (el jar de ~/.m2; sin la posición ni el número de constante de cada instrucción)" \
    sh -c "javap -cp '$JAR_BOOT' -c org.springframework.boot.context.config.ConfigTreeConfigDataLoader | grep 'ConfigTreePropertySource\$Option\.' | sed -E 's/^ +[0-9]+: [a-z]+ +#[0-9]+ +\\/\\/ /    /'"
  # Los secretos, de variables del entorno de Compose: la clave, de
  # OPENROUTER_API_KEY, que ya está; la contraseña de la base, de
  # DB_PASSWORD, sin salto de línea (la lee también PostgreSQL, que no lo
  # recorta en kind). Ningún fichero en disco. El valor no sale: solo de
  # dónde viene cada secreto, con su uid y su mode.
  DB_PASSWORD=$(openssl rand -hex 16)
  export DB_PASSWORD
  consulta secretos "export DB_PASSWORD=\$(openssl rand -hex 16); docker compose config --format json | jq '{secrets, catalogo: .services.catalogo.secrets, db: .services.db.secrets}'" \
    sh -c "docker compose config --format json | jq '{secrets, catalogo: .services.catalogo.secrets, db: .services.db.secrets}'"
  # Error provocado 1, segunda mitad: la clave en environment:.
  cp "$PASOS/compose-clave-en-el-entorno.yaml" "$PROYECTO/"
  consulta compose-clave "cat compose-clave-en-el-entorno.yaml" cat compose-clave-en-el-entorno.yaml
  PASO_TIEMPO=si consulta crear-con-la-clave "OPENROUTER_API_KEY=$CLAVE_FALSA docker compose -f compose.yaml -f compose-clave-en-el-entorno.yaml create catalogo (la clave falsa)" \
    env "OPENROUTER_API_KEY=$CLAVE_FALSA" docker compose -f compose.yaml -f compose-clave-en-el-entorno.yaml create catalogo
  consulta inspect-con-la-clave "docker inspect $CONTENEDOR --format '{{json .Config.Env}}' | jq" \
    sh -c "docker inspect '$CONTENEDOR' --format '{{json .Config.Env}}' | jq"
  consulta bajar-con-la-clave "docker compose down -v; rm compose-clave-en-el-entorno.yaml" \
    sh -c "docker compose down -v && rm compose-clave-en-el-entorno.yaml"
  desde=$(($(lineas_registro) + 1))
  COMPOSE_VIO=si compose levantar "desde cero: un volumen nuevo" up -d --wait
  consulta entorno-del-contenedor "docker inspect $CONTENEDOR --format '{{json .Config.Env}}' | jq" \
    sh -c "docker inspect '$CONTENEDOR' --format '{{json .Config.Env}}' | jq"
  consulta secretos-montados "docker compose exec catalogo ls -ln /run/secrets; docker compose exec db ls -ln /run/secrets; docker compose exec catalogo sh -c 'env | grep -c OPENROUTER'" \
    sh -c "docker compose exec -T catalogo ls -ln /run/secrets && echo && docker compose exec -T db ls -ln /run/secrets && echo && echo \"Variables del contenedor con OPENROUTER: \$(docker compose exec -T catalogo sh -c 'env | grep -c OPENROUTER || true')\""
  registro_catalogo registro-arranque catalogo
  tramos+=("levantar:$desde:$(lineas_registro)")
  FILAS_ORDEN="docker compose exec db psql -U catalogo -c \"$FILAS\""
  secuencia compose "localhost:$PUERTO" "$tmp/compose" docker compose exec -T db psql -U catalogo -c "$FILAS"
  consulta estado "docker compose ps" docker compose ps
  echo

  echo "Salud y límites"
  consulta salud "curl -s localhost:$PUERTO/actuator/health | jq; curl -s localhost:$PUERTO/actuator/health/liveness; curl -s localhost:$PUERTO/actuator/health/readiness" \
    sh -c "curl -s localhost:$PUERTO/actuator/health | jq && curl -s localhost:$PUERTO/actuator/health/liveness && echo && curl -s localhost:$PUERTO/actuator/health/readiness && echo"
  consulta probes-del-jar "unzip -p spring-boot-health-4.2.1.jar META-INF/spring-configuration-metadata.json | jq -c '.properties[] | select(.name == \"management.endpoint.health.probes.enabled\" or .name == \"management.endpoint.health.show-details\") | {name, defaultValue}' (el jar de ~/.m2)" \
    sh -c "unzip -p '$JAR_HEALTH' META-INF/spring-configuration-metadata.json | jq -c '.properties[] | select(.name == \"management.endpoint.health.probes.enabled\" or .name == \"management.endpoint.health.show-details\") | {name, defaultValue}'"
  # Error provocado 2: una salud que llama al modelo, con el proveedor
  # falso del 5, que responde siempre 429.
  falso_arrancar 429
  consulta proveedor-falso "java $FALSO $PUERTO_FALSO 429 (en segundo plano; la primera línea que escribe)" \
    sed -n 1p "$tmp/falso.log"
  cp "$PASOS/ModeloHealthIndicator.java" "$PROYECTO/$PAQUETE/"
  cp "$PASOS/compose-proveedor-falso.yaml" "$PROYECTO/"
  CLAVE_DEL_PROVEEDOR_FALSO=clave-del-proveedor-falso
  export CLAVE_DEL_PROVEEDOR_FALSO
  consulta compose-falso "cat compose-proveedor-falso.yaml; export CLAVE_DEL_PROVEEDOR_FALSO=clave-del-proveedor-falso" \
    cat compose-proveedor-falso.yaml
  PASO_TIEMPO=si consulta construir-salud "docker compose build --progress=plain catalogo (con ModeloHealthIndicator.java en $PAQUETE)" \
    docker compose --progress=plain build catalogo
  recorte_construccion construir-salud
  local linea_falso
  linea_falso=$(($(wc -l < "$tmp/falso.log") + 1))
  compose levantar-salud-del-modelo "con compose-proveedor-falso.yaml y la imagen con ModeloHealthIndicator" \
    -f compose.yaml -f compose-proveedor-falso.yaml up -d --wait
  consulta estado-salud-del-modelo "docker compose ps -a; docker inspect $CONTENEDOR --format '{{json .State.Health}}' | jq '{Status, FailingStreak, ultima: .Log[-1]}'" \
    sh -c "docker compose -f compose.yaml -f compose-proveedor-falso.yaml ps -a && echo && docker inspect '$CONTENEDOR' --format '{{json .State.Health}}' | jq '{Status, FailingStreak, ultima: .Log[-1]}'"
  consulta salud-del-modelo "curl -s -w '\\nHTTP %{http_code}, en %{time_total} s\\n' localhost:$PUERTO/actuator/health" \
    sh -c "curl -s -w '\\nHTTP %{http_code}, en %{time_total} s\\n' localhost:$PUERTO/actuator/health"
  registro_catalogo registro-salud-del-modelo catalogo
  falso_visto falso-salud-del-modelo "$linea_falso"
  rm "$PROYECTO/$PAQUETE/ModeloHealthIndicator.java"
  PASO_TIEMPO=si consulta construir-sin-salud "docker compose build --progress=plain catalogo (sin ModeloHealthIndicator.java)" \
    docker compose --progress=plain build catalogo
  recorte_construccion construir-sin-salud
  # Con el almacén de containerd, el Id de la imagen es el de su índice,
  # que lleva la atestación de la construcción con su fecha: cambia en cada
  # una. Lo que se compara son las capas.
  consulta mismas-capas "docker image inspect $IMAGEN --format '{{json .RootFS.Layers}}' | jq -r '.[]', frente a las de construir-con-compose (diff)" \
    sh -c "docker image inspect '$IMAGEN' --format '{{json .RootFS.Layers}}' | jq -r '.[]' > '$tmp/capas-2' && diff '$tmp/capas' '$tmp/capas-2' && echo \"Las mismas \$(wc -l < '$tmp/capas' | tr -d ' ') capas.\""
  linea_falso=$(($(wc -l < "$tmp/falso.log") + 1))
  compose levantar-sin-salud-del-modelo "con compose-proveedor-falso.yaml y la imagen sin ModeloHealthIndicator" \
    -f compose.yaml -f compose-proveedor-falso.yaml up -d --wait
  consulta salud-sin-el-modelo "curl -s -w '\\nHTTP %{http_code}\\n' localhost:$PUERTO/actuator/health" \
    sh -c "curl -s -w '\\nHTTP %{http_code}\\n' localhost:$PUERTO/actuator/health"
  http peticion-con-429 "curl -s localhost:$PUERTO/asistente/peticiones -H 'Content-Type: text/plain;charset=UTF-8' -H 'X-Usuario: $USUARIO_TIENDA' -d '¿Cuánto cuesta el teclado?' | jq (con el proveedor falso)" \
    "localhost:$PUERTO/asistente/peticiones" -H 'Content-Type: text/plain;charset=UTF-8' \
    -H "X-Usuario: $USUARIO_TIENDA" --data-binary '¿Cuánto cuesta el teclado?'
  consulta salud-tras-el-429 "curl -s -w '\\nHTTP %{http_code}\\n' localhost:$PUERTO/actuator/health" \
    sh -c "curl -s -w '\\nHTTP %{http_code}\\n' localhost:$PUERTO/actuator/health"
  falso_visto falso-sin-salud-del-modelo "$linea_falso"
  # Lo que no se publica, y el enmascarado si se publicara.
  consulta no-publicado "curl -s localhost:$PUERTO/actuator | jq -c '._links | keys'; curl -s -o /dev/null -w '%{http_code}\\n' localhost:$PUERTO/actuator/env; ... /actuator/configprops" \
    sh -c "curl -s localhost:$PUERTO/actuator | jq -c '._links | keys' && curl -s -o /dev/null -w '/actuator/env: %{http_code}\\n' localhost:$PUERTO/actuator/env && curl -s -o /dev/null -w '/actuator/configprops: %{http_code}\\n' localhost:$PUERTO/actuator/configprops"
  consulta show-values-del-jar "unzip -p spring-boot-actuator-autoconfigure-4.2.1.jar META-INF/spring-configuration-metadata.json | jq -c '.properties[] | select(.name | test(\"^management\\\\.endpoint\\\\.(env|configprops)\\\\.show-values\$\")) | {name, defaultValue}' (el jar de ~/.m2)" \
    sh -c "unzip -p '$JAR_ACTUATOR' META-INF/spring-configuration-metadata.json | jq -c '.properties[] | select(.name | test(\"^management\\\\.endpoint\\\\.(env|configprops)\\\\.show-values\$\")) | {name, defaultValue}'"
  local publicar="MANAGEMENT_ENDPOINTS_WEB_EXPOSURE_INCLUDE=health,metrics,env,configprops"
  local env_orden="curl -s localhost:$PUERTO/actuator/env/spring.ai.openai.api-key | jq; curl -s localhost:$PUERTO/actuator/env/OPENROUTER_API_KEY | jq"
  local env_hacer="curl -s localhost:$PUERTO/actuator/env/spring.ai.openai.api-key | jq && curl -s localhost:$PUERTO/actuator/env/OPENROUTER_API_KEY | jq"
  # Las variables de Spring Boot van a catalogo por un fichero de
  # environment: de más, en tmp; la cabecera lo dice.
  printf 'services:\n  catalogo:\n    environment:\n      MANAGEMENT_ENDPOINTS_WEB_EXPOSURE_INCLUDE: health,metrics,env,configprops\n' > "$tmp/publicar.yaml"
  compose levantar-con-env "con compose-proveedor-falso.yaml y, en environment:, $publicar (un fichero de Compose de más, del guion)" \
    -f compose.yaml -f compose-proveedor-falso.yaml -f "$tmp/publicar.yaml" up -d --wait
  consulta env-enmascarado "$env_orden" sh -c "$env_hacer"
  printf '      MANAGEMENT_ENDPOINT_ENV_SHOW_VALUES: always\n' >> "$tmp/publicar.yaml"
  compose levantar-con-show-values "con compose-proveedor-falso.yaml y, en environment:, $publicar y MANAGEMENT_ENDPOINT_ENV_SHOW_VALUES=always (un fichero de Compose de más, del guion)" \
    -f compose.yaml -f compose-proveedor-falso.yaml -f "$tmp/publicar.yaml" up -d --wait
  consulta env-sin-enmascarar "$env_orden" sh -c "$env_hacer"
  kill -TERM -- -"$falso" 2>/dev/null || true
  wait "$falso" 2>/dev/null || true
  falso=""
  rm "$PROYECTO/compose-proveedor-falso.yaml"
  echo

  echo "Un perfil por modelo y por proveedor"
  consulta otro-modelo "MODELO_CHAT=$SEGUNDO docker compose config --format json | jq '.services.catalogo.environment'" \
    sh -c "MODELO_CHAT='$SEGUNDO' docker compose config --format json | jq '.services.catalogo.environment'"
  desde=$(($(lineas_registro) + 1))
  salud_al_arrancar salud-al-arrancar "otra vez con compose.yaml solo, la clave de OPENROUTER_API_KEY y el mismo volumen: el contenedor se rehace"
  registro_catalogo registro-segundo-arranque catalogo
  FILAS_ORDEN="docker compose exec db psql -U catalogo -c \"$FILAS\""
  consulta filas-segundo-arranque "$FILAS_ORDEN" docker compose exec -T db psql -U catalogo -c "$FILAS"
  tramos+=("segundo-arranque:$desde:$(lineas_registro)")
  # Error provocado 3: dos réplicas con la ingesta al arrancar.
  cp "$PASOS/compose-dos-replicas.yaml" "$PROYECTO/"
  consulta compose-replicas "cat compose-dos-replicas.yaml" cat compose-dos-replicas.yaml
  consulta parar-catalogo "docker compose rm -s -f catalogo (el contenedor de catalogo, parado y borrado; la base y su volumen se quedan)" \
    docker compose rm -s -f catalogo
  desde=$(($(lineas_registro) + 1))
  COMPOSE_VIO=si compose levantar-dos-replicas "con compose-dos-replicas.yaml: dos contenedores de catalogo a la vez" \
    -f compose.yaml -f compose-dos-replicas.yaml up -d --wait
  consulta registro-dos-replicas "docker compose logs -t catalogo | grep -E 'Ingesta al arrancar|Started CatalogoApplication|ERROR|Exception' (con la fecha que pone Docker a cada línea)" \
    sh -c "docker compose -f compose.yaml -f compose-dos-replicas.yaml logs -t catalogo | grep -E 'Ingesta al arrancar|Started CatalogoApplication|ERROR|Exception' | cut -c1-300"
  consulta embeddings-dos-replicas "de salidas/registro.jsonl, desde la línea $desde, las peticiones a /embeddings: cuándo llegó cada una a registro.py (inicio, hora de tu máquina) y cuánto tardó" \
    sh -c "tail -n +$desde '$SALIDAS/registro.jsonl' | jq -r 'select(.ruta | endswith(\"/embeddings\")) | \"\\(.inicio)  HTTP \\(.codigo) en \\(.ms) ms, \\(.peticion.input | length) textos\"'"
  consulta filas-dos-replicas "$FILAS_ORDEN" docker compose exec -T db psql -U catalogo -c "$FILAS"
  consulta estado-dos-replicas "docker compose -f compose.yaml -f compose-dos-replicas.yaml ps -a" \
    docker compose -f compose.yaml -f compose-dos-replicas.yaml ps -a
  tramos+=("dos-replicas:$desde:$(lineas_registro)")
  consulta bajar "docker compose -f compose.yaml -f compose-dos-replicas.yaml down -v; rm compose-dos-replicas.yaml" \
    sh -c "docker compose -f compose.yaml -f compose-dos-replicas.yaml down -v && rm compose-dos-replicas.yaml"
  echo

  echo "En kind"
  cp "$PASOS/chart/values.yaml" "$PASOS/chart/values-kind.yaml" "$PROYECTO/chart/"
  cp "$PASOS/chart/templates/deployment.yaml" "$PROYECTO/chart/templates/"
  consulta chart-diff "diff -r <chart de ejemplos/partida-docker-kubernetes/catalogo> chart" diff -r "$CHART" chart
  PASO_TIEMPO=si consulta kind-crear "kind create cluster --name $CLUSTER --image $NODO --kubeconfig $KUBECONFIG --wait 120s" \
    kind create cluster --name "$CLUSTER" --image "$NODO" --kubeconfig "$KUBECONFIG" --wait 120s
  consulta kind-contexto "kubectl config get-contexts (con KUBECONFIG=$KUBECONFIG)" kubectl config get-contexts
  PASO_TIEMPO=si consulta kind-cargar "kind load docker-image $IMAGEN --name $CLUSTER" \
    kind load docker-image "$IMAGEN" --name "$CLUSTER"
  consulta secreto-kubernetes "kubectl create namespace $NS; printf 'password=%s\\nOPENROUTER_API_KEY=%s\\n' \"\$DB_PASSWORD\" \"\$OPENROUTER_API_KEY\" | kubectl -n $NS create secret generic catalogo-db --from-env-file=/dev/stdin" \
    sh -c "kubectl create namespace '$NS' && printf 'password=%s\\nOPENROUTER_API_KEY=%s\\n' \"\$DB_PASSWORD\" \"\$OPENROUTER_API_KEY\" | kubectl -n '$NS' create secret generic catalogo-db --from-env-file=/dev/stdin"
  # PROVEEDOR_URL se añade al env: de values-kind.yaml con un fichero de
  # valores del guion (una lista de Helm se sustituye entera).
  { echo "env:"
    echo "  - name: MODELO_CHAT"
    echo "    value: $MODELO"
    echo "  - name: MODELO_EMBEDDINGS"
    echo "    value: $EMBEDDINGS"
    echo "  - name: PROVEEDOR_URL"
    echo "    value: $PROVEEDOR_URL"; } > "$tmp/registro-kind.yaml"
  desde=$(($(lineas_registro) + 1))
  PASO_TIEMPO=si PASO_VIO=si consulta helm-install "helm install catalogo chart -n $NS -f chart/values-kind.yaml -f <el de PROVEEDOR_URL=$PROVEEDOR_URL, del guion> --wait --timeout 10m" \
    helm install catalogo chart -n "$NS" -f chart/values-kind.yaml -f "$tmp/registro-kind.yaml" --wait --timeout 10m
  consulta pods "kubectl -n $NS get pods" kubectl -n "$NS" get pods
  paso registro-pod "kubectl -n $NS logs deploy/catalogo" kubectl -n "$NS" logs deploy/catalogo -c catalogo
  recorte_registro registro-pod
  tramos+=("kind-arranque:$desde:$(lineas_registro)")
  consulta sondas "kubectl -n $NS describe pod -l app=catalogo | grep -E '^ +(Liveness|Readiness|Startup):'" \
    sh -c "kubectl -n '$NS' describe pod -l app=catalogo | grep -E '^ +(Liveness|Readiness|Startup):'"
  consulta solo-lectura "kubectl -n $NS exec deploy/catalogo -c catalogo -- touch /app/salidas/prueba" \
    kubectl -n "$NS" exec deploy/catalogo -c catalogo -- touch /app/salidas/prueba
  set -m
  kubectl -n "$NS" port-forward svc/catalogo "$PUERTO_KIND:80" > "$tmp/reenvio.log" 2>&1 &
  reenvio=$!
  set +m
  for i in $(seq 30); do
    grep -q '^Forwarding from' "$tmp/reenvio.log" && break
    sleep 1
  done
  consulta reenvio "kubectl -n $NS port-forward svc/catalogo $PUERTO_KIND:80 (en segundo plano; lo que escribe al empezar)" \
    cat "$tmp/reenvio.log"
  FILAS_ORDEN="kubectl -n $NS exec postgres-0 -- psql -U catalogo -c \"$FILAS\""
  secuencia kind "localhost:$PUERTO_KIND" "$tmp/kind" kubectl -n "$NS" exec postgres-0 -- psql -U catalogo -c "$FILAS"
  consulta salidas-en-tmp "kubectl -n $NS exec deploy/catalogo -c catalogo -- find /tmp/salidas -name '*.json'" \
    kubectl -n "$NS" exec deploy/catalogo -c catalogo -- find /tmp/salidas -name '*.json'
  consulta comparacion "lo mismo de la secuencia en Compose y en kind (medir.py comparar)" \
    python3 "$CARPETA/medir.py" comparar "$tmp/compose" "$tmp/kind"
  kill -TERM -- -"$reenvio" 2>/dev/null || true
  wait "$reenvio" 2>/dev/null || true
  reenvio=""
  PASO_TIEMPO=si consulta kind-borrar "kind delete cluster --name $CLUSTER --kubeconfig $KUBECONFIG" \
    kind delete cluster --name "$CLUSTER" --kubeconfig "$KUBECONFIG"
  echo

  echo "Lo que ha costado"
  verify verify "todas las pruebas sin red, con Cap19Test"
  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  # /api/v1/key tarda en sumar las últimas peticiones: espera hasta 5 min a
  # que la diferencia llegue a la suma de usage.cost de registro.py.
  suma=$(python3 -c '
import json, sys
sys.path.insert(0, sys.argv[2])
import medir
total = 0.0
for linea in open(sys.argv[1]):
    total += medir.uso(json.loads(linea)).get("cost") or 0
print(total)' "$SALIDAS/registro.jsonl" "$CARPETA")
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
    echo "dólares; las de cada tramo con nombre, y la diferencia de usage en"
    echo "$URL/key."
    echo
    python3 "$CARPETA/medir.py" gasto "$SALIDAS/registro.jsonl" "1:$(lineas_registro)"
    local t nombre desde_t hasta_t
    for t in "${tramos[@]}"; do
      IFS=: read -r nombre desde_t hasta_t <<< "$t"
      echo
      echo "$nombre (líneas $desde_t a $hasta_t de registro.jsonl):"
      if [[ "$hasta_t" -lt "$desde_t" ]]; then echo "  ninguna petición"; continue; fi
      python3 "$CARPETA/medir.py" gasto "$SALIDAS/registro.jsonl" "$desde_t:$hasta_t" | sed 's/^/  /'
    done
    echo
    echo "usage de la clave: $uso_antes antes de la primera petición y $uso_despues al terminar"
    echo "Diferencia: $(python3 -c "print(f'{$uso_despues - $uso_antes:.10f}'.rstrip('0').rstrip('.'))") dólares"; } > "$fichero"
  guardado
  python3 "$CARPETA/medir.py" gasto "$SALIDAS/registro.jsonl" "1:$(lineas_registro)" | sed 's/^/  /'
  grep '^Diferencia' "$fichero" | sed 's/^/  /'
  if python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes > $TOPE else 1)"; then
    echo "El gasto pasa del tope de $TOPE dólares." >&2
    return 1
  fi
  echo "Pruebas de catalogo: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$ultimo_verify" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  # 2: ejemplos/cap19 todavía sin commit; 1: diferencias.
  comparar
  [[ $? -ne 1 ]] || return 1
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=${PIPESTATUS[0]}
set -e
recorta < "$tmp/terminal.txt" > "$SALIDAS/terminal.txt"

if grep -rqF -- "$OPENROUTER_API_KEY" "$SALIDAS"; then
  rm -rf "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
