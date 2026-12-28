#!/usr/bin/env bash
# ejemplos/cap18/ejecutar.sh — los pasos del capítulo 18 en el orden del
# texto: qué mide Spring AI (management.endpoints.web.exposure.include con
# metrics, /actuator/metrics al arrancar, tras la ingesta y tras una
# pregunta con RAG, las métricas gen_ai.client.operation y
# gen_ai.client.token.usage con sus etiquetas, los nombres de
# AiObservationMetricNames y AiObservationMetricAttributes en el jar, y la
# pregunta como etiqueta de una métrica con Cap18Test); tokens y coste (la
# familia herramientas del juego de casos por POST /asistente/peticiones,
# gen_ai.client.token.usage por gen_ai.token.type cotejada con
# CuentaAdvisor, el registro de salidas y registro.py, el precio de
# nvidia/nemotron-3.5-super-vl en /api/v1/models y el coste estimado); dónde
# se va el tiempo (los cuatro turnos del 11 por
# POST /asistente/conversaciones/{id}/mensajes y la tabla de tiempos por
# pieza); respuesta por partes (entity() en la llamada por partes,
# AsistenteStreamController con curl -N frente a la misma pregunta sin
# partes, los advisors propios que solo son CallAdvisor, un StreamAdvisor
# que junta el flujo, y los advisors propios también StreamAdvisor, con el
# usage de la última parte y Cap18Test); qué recortar (topK 4 y 2 con cinco
# preguntas del juego, la vista de 2 eventos con los cuatro turnos, el
# puesto de la frase en la evaluación del 16 y la familia herramientas con
# el segundo modelo en el enrutado); la caché semántica en el BOM; lo que
# ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, javap, lsof y Docker con Compose (el contexto activo; con
# colima, el suyo), red y la clave de la API en
# OPENROUTER_API_KEY. El modelo de chat, nvidia/nemotron-3.5-super-vl:free,
# y el segundo, particle-ai/particle-1:free (solo en el enrutado de «Qué
# recortar»), son gratuitos y cuentan en el límite diario de peticiones
# (unas 110 en este guion, más los 429 del segundo; salidas/NN-coste.txt da
# las que fueron) y en el de 20 por minuto. Antes de la primera, el guion
# lee en /api/v1/key las que quedan hoy y se para si son menos de CUPO (por
# defecto 150). El de embeddings, intfloat/multilingual-e5-large, es de
# pago: lo llaman la ingesta (33 fragmentos) y cada pregunta. Ningún modelo
# de pago de chat se llama: el coste estimado es una multiplicación por el
# precio que da /api/v1/models. La clave no se escribe en ningún fichero:
# al terminar, el guion la busca en salidas/ e informes/ y, si estuviera,
# las borra todas.
#
# Las imágenes fijadas por su huella tienen que estar ya en Docker (con
# docker pull): pgvector/pgvector:1.0.0-pg18@sha256:63e9cea0…
# y testcontainers/ryuk@sha256:7c1a8a9a…. Testcontainers pide
# testcontainers/ryuk:0.14.0 por su etiqueta, y la etiqueta se queda: con
# el almacén de containerd, docker image rm de la etiqueta borra también la
# imagen fijada por su huella (comprobado el 2026-12-24 en el guion del 7).
# El guion dice si apunta a la huella fijada. No mide el tamaño de ninguna
# imagen.
#
# Docker: el guion se para si ya hay contenedores, volúmenes o redes del
# proyecto de Compose catalogo-desarrollo (el name: de
# compose-desarrollo.yaml), porque los borra con docker compose down -v al
# terminar. La base empieza vacía (un volumen nuevo); la ingesta la llena
# una vez y se queda para todos los arranques. Los contenedores de
# Testcontainers los borra Ryuk. ~/.testcontainers.properties de esta
# máquina apaga Ryuk; el guion lo enciende
# (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector, y con
# colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap18 del
# repositorio, que se borra y se crea de nuevo) desde ejemplos/cap17/catalogo
# del commit REF (por defecto HEAD), sacado con git archive: el estado en
# que lo deja el capítulo 17, no el árbol de trabajo. Va a
# OBRA/cap18/catalogo, y ejemplos/documentos del mismo commit a
# OBRA/documentos (../../documentos desde catalogo). Sobre esa copia aplica
# los pasos con las órdenes del texto (docker compose, ./mvnw
# spring-boot:run, curl, curl -N, ./mvnw compile, ./mvnw verify) y con los
# ficheros de pasos/catalogo, en este orden: application-sin-enrutado.properties;
# Cap18Test-metricas.java con DocumentosController-etiqueta.java, y otra
# vez el DocumentosController.java del 17; ConversacionService-entity.java;
# ConversacionService.java, AsistenteStreamController.java, ModeloFalso.java
# y Cap18Test.java; RegistroSalidasAdvisor-junta.java;
# RegistroSalidasAdvisor.java, EnmascararDatosAdvisor.java y
# LimitePorMinuto.java; EnrutadorPeticiones.java y application.properties.
# Los ficheros sin sufijo son los finales; cada «-sufijo» va con su nombre
# sin él. Las propiedades de los recortes (top-k, ultimos-eventos y el
# modelo del enrutado) van como argumentos de ./mvnw spring-boot:run. No
# lee ni escribe ejemplos/cap18/catalogo. Al final compara
# OBRA/cap18/catalogo con ejemplos/cap18/catalogo del commit REF, sacado
# con git archive, y lo guarda en salidas/final-diff.txt; con el argumento
# comparar, solo hace esa comparación sobre el OBRA de una ejecución
# anterior, y añade el resultado al final de salidas/terminal.txt. Si hay
# diferencias, el guion sale con 1; si ejemplos/cap18 todavía no está en
# REF, lo dice y sigue. Maven no
# rehace ningún bloqueo de dependencias: todo lo que usa está en
# pom.xml y en ~/.m2.
#
# catalogo arranca como servidor web en el puerto PUERTO (por defecto 8080,
# por SERVER_PORT); el guion se para si está ocupado. Cada arranque
# empieza con las métricas a cero: Micrometer las guarda en la memoria del
# proceso. Las llamadas al proveedor pasan por registro.py, en 127.0.0.1,
# que las reenvía a https://openrouter.ai sin cambiar ruta, cuerpo ni
# clave (las de "stream": true, parte a parte, según llegan), corta
# cualquier modelo que no acabe en :free y no sea
# intfloat/multilingual-e5-large, y guarda cada petición y su respuesta,
# sin la cabecera Authorization, en salidas/registro.jsonl, con el momento
# en que llegó y, en las de por partes, cuándo llegó la primera parte con
# texto. Antes de la primera petición y al final lee el uso de la clave en
# /api/v1/key, y sale con error si ha subido más de TOPE dólares (por
# defecto 1, el límite que tiene además la propia clave del libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber; en los que llaman a catalogo, cada petición que vio registro.py
# mientras tanto, con su duración y sus tokens) y la salida real; los
# arranques con ./mvnw spring-boot:run y las ejecuciones de ./mvnw verify,
# además, en NN-nombre-recortada.txt (la cabecera de cada recorte dice qué
# quita). Las respuestas por partes se miden con partes.py, que da a cada
# línea de curl -N los segundos desde que se lanzó; las tablas las hace
# medir.py con lo que guardaron registro.py, curl y /actuator/metrics. Cada
# informe de Cap18Test (target/cap18/ del proyecto) se copia a
# informes/NOMBRE.txt y a salidas/NN-informe-nombre.txt con su cabecera. Lo
# que guarda RegistroSalidasAdvisor (una carpeta salidas/AAAA-MM-DD/ dentro
# del proyecto) se copia al terminar a salidas/registro-salidas. Las rutas
# de OBRA se cambian por «…», la carpeta personal por «~» (también en las
# cabeceras) y el usuario de la máquina por «…». Lo que escribe en la
# terminal queda en salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap18}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
# Si no es el 8080, la cabecera de cada arranque lo dice: el registro de
# Tomcat da ese puerto.
puerto_web=""
[[ "$PUERTO" == 8080 ]] || puerto_web="SERVER_PORT=$PUERTO"
TOPE=${TOPE:-1}
CUPO=${CUPO:-150}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
SEGUNDO=particle-ai/particle-1:free
SEGUNDO_FECHADO=particle-ai/particle-1-20261027
EMBEDDINGS=intfloat/multilingual-e5-large
# El modelo del libro sin :free: su precio, para el coste estimado. No se
# llama nunca (registro.py lo cortaría).
DE_PAGO=nvidia/nemotron-3.5-super-vl
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
M2=$HOME/.m2/repository/org/springframework/ai
JAR_COMMONS=$M2/spring-ai-commons/2.1.1/spring-ai-commons-2.1.1.jar
BOM=$M2/spring-ai-bom/2.1.1/spring-ai-bom-2.1.1.pom
PASOS=$CARPETA/pasos/catalogo
SALIDAS=$CARPETA/salidas
INFORMES=$CARPETA/informes
PROYECTO=$OBRA/cap18/catalogo
DOCUMENTOS=$OBRA/documentos
PAQUETE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
DES=compose-desarrollo.yaml
USUARIO_TIENDA=lucia.ferrer
# Los cuatro turnos de la conversación del capítulo 11 (su ejecutar.sh).
TURNOS=("¿Cuánto dura la pila del ratón?" "¿Y cómo sé que se está acabando?"
  "¿Y la garantía?" "¿Y cuánto pesa?")
MEDIR=(python3 "$CARPETA/medir.py")
recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap18|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap18/catalogo frente al de ejemplos del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "${REF}:ejemplos/cap18/catalogo" 2>/dev/null; then
    echo "ejemplos/cap18/catalogo no está en ${REF}: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 2
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap18/catalogo | tar -x -C "$tmp"
  arbol=$(git -C "$REPO" rev-parse "${REF}:ejemplos/cap18/catalogo")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo
    echo "Orden: diff -r --exclude=target --exclude=salidas <ejemplos/cap18/catalogo de $REF> …/cap18/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse ${REF}:ejemplos/cap18/catalogo)"
    if diff -r --exclude=target --exclude=salidas "$tmp/ejemplos/cap18/catalogo" \
        "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    rm -rf "${tmp:?}"
    echo "Comparación con ejemplos/cap18/catalogo de ${REF}: sin diferencias."
  else
    rm -rf "${tmp:?}"
    echo "Comparación con ejemplos/cap18/catalogo de ${REF}: hay diferencias (salidas/final-diff.txt)."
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
for programa in git curl jq python3 java javap lsof docker; do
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
for ruta in ejemplos/cap17/catalogo/pom.xml ejemplos/documentos/casos.json \
    ejemplos/cap16/informes/linea-base.txt; do
  if ! git -C "$REPO" cat-file -e "${REF}:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
for fichero in "$JAR_COMMONS" "$BOM"; do
  [[ -f "$fichero" ]] || { echo "Falta $fichero: lo descarga ./mvnw verify en este capítulo." >&2; exit 1; }
done
if lsof -nP -iTCP:"$PUERTO" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "El puerto $PUERTO está ocupado: lanza el guion con PUERTO=<otro libre>." >&2
  exit 1
fi
for imagen in "$PGVECTOR" "$RYUK"; do
  docker image inspect "$imagen" >/dev/null 2>&1 ||
    { echo "Falta la imagen $imagen: descárgala con docker pull." >&2; exit 1; }
done
proyecto_compose=catalogo-desarrollo
if [[ -n "$(docker ps -aq --filter "label=com.docker.compose.project=$proyecto_compose")" ]] ||
   [[ -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$proyecto_compose")" ]] ||
   [[ -n "$(docker network ls -q --filter "label=com.docker.compose.project=$proyecto_compose")" ]]; then
  echo "Ya hay contenedores, volúmenes o redes del proyecto de Compose $proyecto_compose:" >&2
  echo "no son de este guion, y los borraría al terminar." >&2
  exit 1
fi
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
app=""
log_app=""
registro=""
arranques=0
parar_procesos() {  # catalogo y registro.py, si siguen vivos
  local p
  for p in "$app" "$registro"; do
    if [[ -n "$p" ]]; then kill -TERM -- -"$p" 2>/dev/null || true; fi
  done
}
limpiar_docker() {  # lo que deja el guion en Docker
  local i
  if [[ -f "$PROYECTO/$DES" ]]; then
    (cd "$PROYECTO" && docker compose -f "$DES" down -v >/dev/null 2>&1 || true)
  fi
  # Ryuk se borra solo unos segundos después de que acabe Maven.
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
mkdir -p "$OBRA/cap18"
n=0
tramos=()

# La lista de modelos del día, para las cabeceras y el precio: no necesita
# clave.
curl -s "$URL/models" -o "$tmp/lista.json"
fechado_de() {
  jq -r --arg m "$1" '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' \
    "$tmp/lista.json" | sed -n 1p
}
hoy=$(fechado_de "$MODELO")
segundo_hoy=$(fechado_de "$SEGUNDO")
for m in "$MODELO" "$SEGUNDO" "$DE_PAGO"; do
  if [[ "$(fechado_de "$m")" == "no está" ]]; then
    echo "$m ya no está en $URL/models." >&2
    exit 1
  fi
done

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

segundos() {  # segundos <s con punto>: con un decimal y coma
  awk -v x="$1" 'BEGIN { printf "%.1f", x }' | tr . ,
}

# vio <desde>: las peticiones que vio registro.py desde la línea <desde>,
# una por línea (medir.py vistas), y su número.
vio() {
  local hasta
  hasta=$(lineas_registro)
  echo "Peticiones que vio registro.py: $((hasta - $1 + 1))"
  if [[ "$hasta" -ge "$1" ]]; then "${MEDIR[@]}" vistas "$SALIDAS/registro.jsonl" "$1:$hasta" | sed 's/^/  /'; fi
}

# cabecera <orden> <resultado> [segundos]: la de cada paso que ejecuta;
# <resultado> es la línea del código de salida.
cabecera() {
  echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
  echo "Orden: $1"
  echo "$2"
  if [[ -n "${3:-}" ]]; then echo "Duración (date +%s, antes y después): $3 s"; fi
  if [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <carpeta> <nombre> <orden en texto> <orden…>: la ejecuta en
# <carpeta> y guarda su salida (también la de error) con la cabecera y el
# código.
paso() {
  local carpeta=$1 nombre=$2 orden=$3 codigo inicio segundos
  shift 3
  siguiente "$nombre"
  inicio=$(date +%s)
  set +e
  (cd "$carpeta" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  segundos=$(($(date +%s) - inicio))
  {
    cabecera "$orden" "Código de salida: $codigo" "${PASO_TIEMPO:+$segundos}"
    echo
    tr -d '\r' < "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# consulta <nombre> <orden del texto> <orden…>: una orden que no pasa por
# Maven, en OBRA/cap18/catalogo, con su cabecera y su código de salida.
consulta() {
  local nombre=$1 orden=$2
  shift 2
  paso "$PROYECTO" "$nombre" "$orden" "$@"
}

# sin_fecha: una línea del registro de Spring Boot sin la fecha, el proceso
# ni el hilo, con el nivel delante; sin las de la pila de llamadas que
# empiezan por «at », cortada a 240 caracteres.
sin_fecha() {
  grep -v -E '^[[:space:]]+at |^[[:space:]]+\.\.\. [0-9]+ (more|common frames omitted)$|^$' |
    sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+[+-][0-9:]+ +([A-Z]+) [0-9]+ --- \[[^]]*\] \[[^]]*\] /\1 /' |
    cut -c1-240 || true
}

# arrancar <nombre> <qué se ve> <argumentos o "">: ./mvnw spring-boot:run en
# segundo plano, como servidor web, hasta que arranca (y lo deja
# arrancado) o termina con error. Guarda el registro de Spring Boot hasta
# ese momento y su recorte; sale con error si no arranca.
arrancar() {
  local nombre=$1 que=$2 argumentos=$3 i orden codigo="" arrancada=no completo
  local maven=(./mvnw spring-boot:run)
  orden="./mvnw spring-boot:run"
  if [[ -n "$argumentos" ]]; then
    maven+=("-Dspring-boot.run.arguments=$argumentos")
    orden="$orden \"-Dspring-boot.run.arguments=$argumentos\""
  fi
  arranques=$((arranques + 1))
  log_app="$tmp/catalogo-$arranques.log"
  set -m
  (cd "$PROYECTO" && exec env "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
    "PROVEEDOR_URL=$via" SERVER_PORT="$PUERTO" "${maven[@]}") > "$log_app" 2>&1 &
  app=$!
  set +m
  siguiente "$nombre"
  for i in $(seq 600); do
    if grep -q 'Started CatalogoApplication' "$log_app"; then arrancada=si; break; fi
    kill -0 "$app" 2>/dev/null || break
    sleep 1
  done
  if [[ "$arrancada" == no ]]; then
    set +e
    wait "$app" 2>/dev/null
    codigo=$?
    set -e
    app=""
  fi
  {
    cabecera "$orden (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS, PROVEEDOR_URL=$via, registro.py, que reenvía a $URL${puerto_web:+, $puerto_web}; $que)" \
      "$([[ "$arrancada" == si ]] && echo "Resultado: arrancó (Started CatalogoApplication); el registro, hasta ese momento" || echo "Resultado: terminó sin arrancar, código de salida $codigo")"
    echo
    cat "$log_app"
  } | recorta > "$fichero"
  printf '%-34s %s\n' "$(basename "$fichero" .txt)" \
    "$([[ "$arrancada" == si ]] && echo arranca || echo 'no arranca')"
  completo=$fichero
  siguiente "$nombre-recortada"
  { echo "Recorte de $(basename "$completo"): el registro de Spring Boot sin la"
    echo "fecha, el proceso ni el hilo de cada línea, sin el dibujo de arranque,"
    echo "sin las líneas de Maven (salvo BUILD FAILURE) y sin las de la pila de"
    echo "llamadas que empiezan por «at », cortadas a 240 caracteres."
    echo
    recorta < "$log_app" | sed '/^  \.   ____/,/:: Spring Boot ::/d' |
      grep -v -E '^\[(INFO|WARNING)\]|^\[ERROR\] [^B]|^\[ERROR\] *$' | sin_fecha; } > "$fichero"
  guardado
  [[ "$arrancada" == si ]] || { echo "catalogo no arranca: el guion se para." >&2; return 1; }
}

# parar: detiene catalogo (Maven y Java) y espera a que acabe y deje libre
# su puerto.
parar() {
  local pid=$app i
  app=""
  [[ -n "$pid" ]] || return 0
  kill -TERM -- -"$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  for i in $(seq 60); do
    kill -0 -- -"$pid" 2>/dev/null || break
    sleep 1
  done
  for i in $(seq 30); do
    lsof -nP -iTCP:"$PUERTO" -sTCP:LISTEN >/dev/null 2>&1 || return 0
    sleep 1
  done
}

# http <nombre> <orden del texto> <argumentos de curl…>: una petición a
# catalogo con curl, con el código HTTP, el tiempo que da curl
# (time_total), lo que vio registro.py mientras tanto y el cuerpo (con jq
# si es JSON). Deja el cuerpo en $tmp/cuerpo.
http() {
  local nombre=$1 orden=$2 antes medida codigo
  shift 2
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/cuerpo"
  medida=$(curl -s --max-time 600 -o "$tmp/cuerpo" -w '%{http_code} %{time_total}' "$@") || true
  codigo=${medida% *}
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "Respuesta de catalogo: HTTP $codigo, en $(segundos "${medida#* }") s (time_total de curl)"
    vio "$antes"
    echo
    if [[ -f "$tmp/cuerpo" ]]; then
      jq . "$tmp/cuerpo" 2>/dev/null || { cat "$tmp/cuerpo"; echo; }
    fi
  } | recorta > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$codigo" "$(segundos "${medida#* }")" \
    "$( (jq -r '.texto // .title // empty' "$tmp/cuerpo" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

# metricas <nombre> <clave=ruta>…: GET /actuator/metrics/<ruta> de cada
# una, con jq (sin -c, para no pasar de 80 caracteres por línea), en un
# paso; cada JSON queda en $tmp/metricas/<clave>.json.
metricas() {
  local nombre=$1 par clave ruta orden=""
  shift
  mkdir -p "$tmp/metricas"
  siguiente "$nombre"
  for par in "$@"; do orden="$orden${orden:+; }curl -s -g 'localhost:$PUERTO/actuator/metrics/${par#*=}' | jq"; done
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo
    for par in "$@"; do
      clave=${par%%=*}
      ruta=${par#*=}
      curl -s -g "localhost:$PUERTO/actuator/metrics/$ruta" -o "$tmp/metricas/$clave.json"
      echo "/actuator/metrics/$ruta"
      jq . "$tmp/metricas/$clave.json" 2>/dev/null || cat "$tmp/metricas/$clave.json"
      echo
    done
  } | recorta > "$fichero"
  guardado
}

# partes <nombre> <id> <mensaje>: GET de la respuesta por partes con curl -N,
# con la hora de llegada de cada línea (partes.py) y lo que vio registro.py.
partes() {
  local nombre=$1 id=$2 mensaje=$3 antes
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  set +e
  python3 "$CARPETA/partes.py" curl -N -s -G "localhost:$PUERTO/asistente/conversaciones/$id/stream" \
    --data-urlencode "mensaje=$mensaje" > "$tmp/partes" 2>&1
  set -e
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -N -s -G localhost:$PUERTO/asistente/conversaciones/$id/stream --data-urlencode 'mensaje=$mensaje'"
    echo "(con partes.py delante: los segundos desde que se lanzó curl, en cada línea que saca)"
    vio "$antes"
    echo
    cat "$tmp/partes"
  } | recorta > "$fichero"
  printf '%-34s %s\n' "$(basename "$fichero" .txt)" "$(grep '^Primera parte' "$tmp/partes" || echo 'sin partes')"
}

# conversacion <prefijo> <id>: los cuatro turnos del 11 por
# POST /asistente/conversaciones/<id>/mensajes, un paso cada uno. Apunta
# su tramo de registro.jsonl en tramo.
conversacion() {
  local prefijo=$1 id=$2 i desde
  desde=$(($(lineas_registro) + 1))
  for i in 1 2 3 4; do
    printf '%s' "${TURNOS[$((i - 1))]}" > "$tmp/turno"
    http "$prefijo-$i" "curl -s localhost:$PUERTO/asistente/conversaciones/$id/mensajes -H 'Content-Type: text/plain;charset=UTF-8' -d '${TURNOS[$((i - 1))]}' | jq" \
      "localhost:$PUERTO/asistente/conversaciones/$id/mensajes" \
      -H 'Content-Type: text/plain;charset=UTF-8' --data-binary @"$tmp/turno"
  done
  tramo="$desde:$(lineas_registro)"
  tramos+=("$prefijo:$tramo")
}

# preguntas <prefijo> <carpeta>: las cinco primeras preguntas del juego de
# casos por GET /asistente/documentos, un paso cada una; cada respuesta, en
# <carpeta>/<id>.json. Apunta su tramo en tramo.
preguntas() {
  local prefijo=$1 carpeta=$2 desde id texto
  mkdir -p "$carpeta"
  desde=$(($(lineas_registro) + 1))
  while IFS=$'\t' read -r id texto; do
    http "$prefijo-${id#pregunta-}" "curl -s -G localhost:$PUERTO/asistente/documentos --data-urlencode 'pregunta=$texto' | jq" \
      -G "localhost:$PUERTO/asistente/documentos" --data-urlencode "pregunta=$texto"
    cp "$tmp/cuerpo" "$carpeta/$id.json" 2>/dev/null || : > "$carpeta/$id.json"
  done < <(jq -r '.preguntas[0:5][] | [.id, .pregunta] | @tsv' "$DOCUMENTOS/casos.json")
  tramo="$desde:$(lineas_registro)"
  tramos+=("$prefijo:$tramo")
}

# herramientas <nombre> <qué> <carpeta>: la familia herramientas del juego
# de casos por POST /asistente/peticiones, en un paso: de cada caso, el
# código, el tiempo y la respuesta (en <carpeta>/<id>.json y <id>.medida),
# con la tabla de medir.py y lo que vio registro.py. Apunta su tramo en
# tramo y el momento en que empieza, en milisegundos, en marca.
herramientas() {
  local nombre=$1 que=$2 carpeta=$3 desde id texto medida
  mkdir -p "$carpeta"
  siguiente "$nombre"
  desde=$(($(lineas_registro) + 1))
  marca=$(python3 -c 'import time; print(int(time.time() * 1000))')
  while IFS=$'\t' read -r id texto; do
    printf '%s' "$texto" > "$tmp/peticion"
    medida=$(curl -s --max-time 900 -o "$carpeta/$id.json" -w '%{http_code} %{time_total}' \
      "localhost:$PUERTO/asistente/peticiones" -H 'Content-Type: text/plain;charset=UTF-8' \
      -H "X-Usuario: $USUARIO_TIENDA" --data-binary @"$tmp/peticion") || true
    echo "$medida" > "$carpeta/$id.medida"
    printf '  %-15s %s\n' "$id" "$medida"
  done < <(jq -r '.herramientas[] | [.id, .peticion] | @tsv' "$DOCUMENTOS/casos.json")
  tramo="$desde:$(lineas_registro)"
  tramos+=("$nombre:$tramo")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: de cada caso de .herramientas de casos.json, curl -s localhost:$PUERTO/asistente/peticiones -H 'Content-Type: text/plain;charset=UTF-8' -H 'X-Usuario: $USUARIO_TIENDA' -d '<peticion>' ($que)"
    echo
    "${MEDIR[@]}" herramientas "$carpeta" "$DOCUMENTOS/casos.json"
    echo
    vio "$desde"
    echo
    echo "Respuestas de catalogo, una por caso (jq -c):"
    while IFS=$'\t' read -r id texto; do
      echo "$id: $(jq -c . "$carpeta/$id.json" 2>/dev/null || cat "$carpeta/$id.json")"
    done < <(jq -r '.herramientas[] | [.id, .peticion] | @tsv' "$DOCUMENTOS/casos.json")
  } | recorta > "$fichero"
  guardado
}

# corte <fichero>: Surefire, Testcontainers, cada fallo con su mensaje
# (cada causa distinta una vez) y el resultado de Maven, cortadas a 240
# caracteres.
corte() {
  awk '# El mensaje de cada AssertionError, hasta la primera línea «at»: entero si
# tiene 16 líneas o menos; si no, las 6 primeras y las 6 últimas.
function volcar(   i) {
  while (nb > 0 && b[nb] == "") nb--
  if (nb <= 16) { for (i = 1; i <= nb; i++) print substr(b[i], 1, 240) }
  else {
    for (i = 1; i <= 6; i++) print substr(b[i], 1, 240)
    print "[… " nb - 12 " líneas del mensaje …]"
    for (i = nb - 5; i <= nb; i++) print substr(b[i], 1, 240)
  }
  nb = 0; dentro = 0
}
dentro && /^\tat / { volcar(); next }
dentro { if (nb > 0 || $0 != "") b[++nb] = $0; next }
/^(org\.opentest4j\.AssertionFailedError|java\.lang\.AssertionError)/ { print substr($0, 1, 240); dentro = 1; nb = 0; next }
/^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time|Failures:|Errors:)|^\[ERROR\] +[A-Za-z0-9.]+Test[.#:]|^\[ERROR\] com\.ejemplo\.|Ryuk started|Creating container for image|Container is started|^Caused by: |^(jakarta\.|tools\.jackson|org\.springframework)[A-Za-z.]*(Exception|Error)/ {
  if (/^Caused by: / && visto[$0]++) next
  linea = $0
  sub(/^[0-9T:.+-]+ +INFO [0-9]+ --- \[[^]]*\] \[ *main\] /, "    ", linea)
  print substr(linea, 1, 240)
}
END { if (dentro) volcar() }' "$1" || true
}

recortar() {  # recortar <nombre>: el recorte del paso anterior
  local completo
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso),"
    echo "las de cada fallo con el mensaje de AssertJ (si pasa de 16 líneas, las"
    echo "6 primeras y las 6 últimas) y el resultado de Maven, cortadas a 240"
    echo "caracteres."
    echo; corte "$completo"; } > "$fichero"
  guardado
}

# sin_modelo <nombre> <qué> [<argumentos de ./mvnw verify…>]: ./mvnw verify
# sin modelo ni clave, con su tiempo y su recorte. catalogo tiene que
# estar parado: Maven rehace target/classes, de donde lee spring-boot:run.
sin_modelo() {
  local nombre=$1 que=$2
  shift 2
  PASO_TIEMPO=si PASO_MODELO="sin modelo: ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL" \
    paso "$PROYECTO" "$nombre" "./mvnw verify $* (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $que)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify "$@"
  ultimo_verify=$fichero
  recortar "$nombre"
}

# informe <fichero de target/cap18> <nombre>: el informe que escribió
# Cap18Test en el paso sin_modelo anterior, copiado a informes/<nombre>.txt
# y a salidas con su cabecera.
informe() {
  local origen=$PROYECTO/target/cap18/$1.txt nombre=$2
  siguiente "informe-$nombre"
  if [[ -f "$origen" ]]; then recorta < "$origen" > "$INFORMES/$nombre.txt"
  else rm -f "$INFORMES/$nombre.txt"; fi
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: target/cap18/$1.txt, el que escribe Cap18Test en"
    echo "$(basename "$ultimo_verify"), copiado a informes/$nombre.txt"
    echo
    if [[ -f "$INFORMES/$nombre.txt" ]]; then cat "$INFORMES/$nombre.txt"
    else echo "No está: la prueba no llegó a escribirlo."; fi; } > "$fichero"
  rm -f "$origen"
  guardado
}

# diferencia <nombre> <antes> <después> <orden del texto>: diff de dos
# ficheros, con su cabecera.
diferencia() {
  consulta "$1" "$4" diff "$2" "$3"
}

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}

# salidas_del_registro <nombre> <desde, en ms>: cuántos ficheros guardó
# RegistroSalidasAdvisor desde ese momento, por etiqueta.
salidas_del_registro() {
  consulta "$1" "de los ficheros de salidas/ del proyecto con la fecha de modificación desde el inicio del paso, cuántos hay de cada etiqueta (la parte del nombre entre la hora y el hash), con python3" \
    python3 - "$PROYECTO/salidas" "$2" <<'EOF'
import collections, pathlib, re, sys
carpeta, desde = pathlib.Path(sys.argv[1]), int(sys.argv[2])
etiquetas = collections.Counter()
for f in carpeta.rglob("*.json"):
    if f.stat().st_mtime * 1000 >= desde:
        m = re.match(r"\d{6}-\d{3}-(.+)-[0-9a-f]{8}(-\d+)?\.json$", f.name)
        etiquetas[m.group(1) if m else f.name] += 1
if not etiquetas:
    print("Ninguna salida guardada desde el inicio del paso.")
for etiqueta, n in sorted(etiquetas.items()):
    print(f"{n:>4} {etiqueta}")
EOF
}

ahora_ms() { python3 -c 'import time; print(int(time.time() * 1000))'; }

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 18 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "Segundo modelo: $SEGUNDO ($segundo_hoy)"
  [[ "$segundo_hoy" == "$SEGUNDO_FECHADO" ]] || echo "Aviso: $SEGUNDO sirve hoy $segundo_hoy, no $SEGUNDO_FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap17/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Peticiones gratuitas que quedan hoy, según $URL/key: $restantes (el guion pide $CUPO)"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i suma marca_paso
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

  echo "El catalogo del capítulo 17"
  git -C "$REPO" archive "$REF" ejemplos/cap17/catalogo ejemplos/documentos | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap17/catalogo" "$OBRA/cap18/"
  cp -R "$tmp/ejemplos/documentos" "$OBRA/"
  DEL17=$tmp/ejemplos/cap17/catalogo
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap17/catalogo ejemplos/documentos,"
    echo "copiados a cap18/catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap18/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap18/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  echo

  echo "Qué mide Spring AI"
  cp "$PASOS/application-sin-enrutado.properties" "$PROYECTO/$RECURSOS/application.properties"
  diferencia propiedades-diff "$DEL17/$RECURSOS/application.properties" "$RECURSOS/application.properties" \
    "diff <application.properties del 17> $RECURSOS/application.properties"
  arrancar servidor "management.endpoints.web.exposure.include=metrics" ""
  consulta metricas-al-arrancar "curl -s localhost:$PUERTO/actuator/metrics | jq '{nombres: (.names | length), de_spring_ai: [.names[] | select(test(\"^(gen_ai|spring\\\\.ai|db\\\\.vector)\"))]}'" \
    sh -c "curl -s localhost:$PUERTO/actuator/metrics | jq '{nombres: (.names | length), de_spring_ai: [.names[] | select(test(\"^(gen_ai|spring\\\\.ai|db\\\\.vector)\"))]}'"
  consulta actuator "curl -s localhost:$PUERTO/actuator | jq -c '._links | keys'" \
    sh -c "curl -s localhost:$PUERTO/actuator | jq -c '._links | keys'"
  http ingesta "curl -s -X POST localhost:$PUERTO/asistente/ingesta | jq" \
    -X POST "localhost:$PUERTO/asistente/ingesta"
  consulta metricas-tras-la-ingesta "curl -s localhost:$PUERTO/actuator/metrics | jq '[.names[] | select(test(\"^(gen_ai|spring\\\\.ai|db\\\\.vector)\"))]'" \
    sh -c "curl -s localhost:$PUERTO/actuator/metrics | jq '[.names[] | select(test(\"^(gen_ai|spring\\\\.ai|db\\\\.vector)\"))]'"
  local pregunta
  pregunta=$(jq -r '.preguntas[0].pregunta' "$DOCUMENTOS/casos.json")
  http pregunta "curl -s -G localhost:$PUERTO/asistente/documentos --data-urlencode 'pregunta=$pregunta' | jq" \
    -G "localhost:$PUERTO/asistente/documentos" --data-urlencode "pregunta=$pregunta"
  consulta metricas-tras-la-pregunta "curl -s localhost:$PUERTO/actuator/metrics | jq '[.names[] | select(test(\"^(gen_ai|spring\\\\.ai|db\\\\.vector)\"))]'" \
    sh -c "curl -s localhost:$PUERTO/actuator/metrics | jq '[.names[] | select(test(\"^(gen_ai|spring\\\\.ai|db\\\\.vector)\"))]'"
  consulta metrica-operacion "curl -s localhost:$PUERTO/actuator/metrics/gen_ai.client.operation | jq" \
    sh -c "curl -s localhost:$PUERTO/actuator/metrics/gen_ai.client.operation | jq"
  consulta metrica-tokens "curl -s localhost:$PUERTO/actuator/metrics/gen_ai.client.token.usage | jq" \
    sh -c "curl -s localhost:$PUERTO/actuator/metrics/gen_ai.client.token.usage | jq"
  metricas metricas-por-etiqueta \
    "chat=gen_ai.client.operation?tag=gen_ai.operation.name:chat" \
    "embedding=gen_ai.client.operation?tag=gen_ai.operation.name:embedding" \
    "entrada=gen_ai.client.token.usage?tag=gen_ai.token.type:input&tag=gen_ai.operation.name:chat" \
    "salida=gen_ai.client.token.usage?tag=gen_ai.token.type:output&tag=gen_ai.operation.name:chat" \
    "cliente=spring.ai.chat.client" "advisor=spring.ai.advisor" "almacen=db.vector.client.operation"
  consulta nombres-del-jar "javap -cp spring-ai-commons-2.1.1.jar -c org.springframework.ai.observation.conventions.AiObservationMetricNames org.springframework.ai.observation.conventions.AiObservationMetricAttributes | grep -E '^public|String gen_ai|putstatic .*Field [A-Z_]+:L' (el jar de ~/.m2; sin la posición ni el número de constante de cada instrucción)" \
    sh -c "javap -cp '$JAR_COMMONS' -c org.springframework.ai.observation.conventions.AiObservationMetricNames org.springframework.ai.observation.conventions.AiObservationMetricAttributes | grep -E '^public|String gen_ai|putstatic .*Field [A-Z_]+:L' | sed -E 's/^ +[0-9]+: (ldc|putstatic) +#[0-9]+ +\\/\\/ /    /'"
  parar
  # Error provocado 2: la pregunta como etiqueta de una métrica.
  cp "$PASOS/Cap18Test-metricas.java" "$PROYECTO/$PRUEBAS/Cap18Test.java"
  cp "$PASOS/DocumentosController-etiqueta.java" "$PROYECTO/$PAQUETE/DocumentosController.java"
  diferencia etiqueta-diff "$DEL17/$PAQUETE/DocumentosController.java" "$PAQUETE/DocumentosController.java" \
    "diff <DocumentosController.java del 17> $PAQUETE/DocumentosController.java"
  sin_modelo cap18-etiqueta "Cap18Test con las métricas, con la pregunta como etiqueta de asistente.preguntas" \
    -Dtest=Cap18Test
  informe observaciones observaciones
  informe cardinalidad cardinalidad-con-etiqueta
  cp "$DEL17/$PAQUETE/DocumentosController.java" "$PROYECTO/$PAQUETE/"
  sin_modelo cap18-sin-etiqueta "la misma prueba, con el DocumentosController del 17" \
    -Dtest='Cap18Test#ningunaEtiquetaLlevaLaPregunta'
  informe cardinalidad cardinalidad
  echo

  echo "Tokens y coste"
  arrancar servidor-tokens "otra vez, con las métricas a cero" ""
  herramientas herramientas "la familia herramientas del juego de casos, con el enrutado del 14" "$tmp/herramientas"
  local tramo_herramientas=$tramo marca_herramientas=$marca
  metricas tokens-por-tipo \
    "entrada=gen_ai.client.token.usage?tag=gen_ai.token.type:input&tag=gen_ai.operation.name:chat" \
    "salida=gen_ai.client.token.usage?tag=gen_ai.token.type:output&tag=gen_ai.operation.name:chat" \
    "total=gen_ai.client.token.usage?tag=gen_ai.token.type:total&tag=gen_ai.operation.name:chat" \
    "modelo=gen_ai.client.token.usage?tag=gen_ai.token.type:output&tag=gen_ai.request.model:$MODELO"
  cp "$tmp/metricas/entrada.json" "$tmp/entrada-herramientas.json"
  cp "$tmp/metricas/salida.json" "$tmp/salida-herramientas.json"
  consulta cotejo "de la familia herramientas: gen_ai.client.token.usage de chat, las cuentas de CuentaAdvisor en cada respuesta, los tokens de los ficheros de salidas/ del paso y el usage de cada respuesta en registro.jsonl (medir.py cotejo)" \
    "${MEDIR[@]}" cotejo "$SALIDAS/registro.jsonl" "$tramo_herramientas" "$tmp/herramientas" \
      "$PROYECTO/salidas" "$marca_herramientas" "$tmp/entrada-herramientas.json" "$tmp/salida-herramientas.json"
  jq --arg m "$DE_PAGO" '.data[] | select(.id == $m) | {id, canonical_slug, pricing: (.pricing | {prompt, completion})}' \
    "$tmp/lista.json" > "$tmp/precio.json"
  consulta precio "curl -s $URL/models | jq '.data[] | select(.id == \"$DE_PAGO\") | {id, canonical_slug, pricing: (.pricing | {prompt, completion})}'" \
    cat "$tmp/precio.json"
  consulta coste-estimado "los tokens de chat de la familia herramientas por el precio de $DE_PAGO, y el coste real de sus embeddings (medir.py coste)" \
    "${MEDIR[@]}" coste "$SALIDAS/registro.jsonl" "$tramo_herramientas" "$tmp/precio.json" "$MODELO"
  parar
  echo

  echo "Dónde se va el tiempo"
  arrancar servidor-tiempos "otra vez, con las métricas a cero" ""
  conversacion tiempos raton-1
  local tramo_vista_20=$tramo
  metricas metricas-de-la-conversacion \
    "http=http.server.requests?tag=uri:/asistente/conversaciones/%7Bid%7D/mensajes" \
    "cliente=spring.ai.chat.client" \
    "chat=gen_ai.client.operation?tag=gen_ai.operation.name:chat" \
    "embedding=gen_ai.client.operation?tag=gen_ai.operation.name:embedding" \
    "busqueda=db.vector.client.operation?tag=db.operation.name:query" \
    "rag=spring.ai.advisor?tag=spring.ai.advisor.name:RetrievalAugmentationAdvisor"
  consulta tabla-tiempos "la tabla de tiempos por pieza de los cuatro turnos, con las métricas del paso anterior y la duración de cada petición en registro.jsonl (medir.py tiempos)" \
    "${MEDIR[@]}" tiempos "$SALIDAS/registro.jsonl" "$tramo_vista_20" "$tmp/metricas"
  parar
  echo

  echo "Respuesta por partes"
  # Error provocado 1: entity() en la llamada por partes.
  cp "$PASOS/ConversacionService-entity.java" "$PROYECTO/$PAQUETE/ConversacionService.java"
  PASO_TIEMPO=si paso "$PROYECTO" compilar-entity "./mvnw -q compile (ConversacionService con .stream().entity(Respuesta.class))" \
    ./mvnw -q compile
  cp "$PASOS/ConversacionService.java" "$PASOS/AsistenteStreamController.java" "$PROYECTO/$PAQUETE/"
  cp "$PASOS/ModeloFalso.java" "$PASOS/Cap18Test.java" "$PROYECTO/$PRUEBAS/"
  diferencia servicio-diff "$DEL17/$PAQUETE/ConversacionService.java" "$PAQUETE/ConversacionService.java" \
    "diff <ConversacionService.java del 17> $PAQUETE/ConversacionService.java"
  arrancar servidor-por-partes "AsistenteStreamController; los advisors propios del 17, solo CallAdvisor" ""
  marca_paso=$(ahora_ms)
  partes por-partes partes-1 "$pregunta"
  printf '%s' "$pregunta" > "$tmp/turno"
  http sin-partes "curl -s localhost:$PUERTO/asistente/conversaciones/partes-2/mensajes -H 'Content-Type: text/plain;charset=UTF-8' -d '$pregunta' | jq" \
    "localhost:$PUERTO/asistente/conversaciones/partes-2/mensajes" \
    -H 'Content-Type: text/plain;charset=UTF-8' --data-binary @"$tmp/turno"
  salidas_del_registro registro-salidas-por-partes "$marca_paso"
  parar
  sin_modelo cap18-advisors-del-17 "Cap18Test con los advisors propios del 17, que solo son CallAdvisor" \
    -Dtest='Cap18Test#enElFlujoActuanLosAdvisorsPropios'
  informe advisors-en-el-flujo advisors-del-17
  # Error provocado 3: un StreamAdvisor que junta el flujo.
  cp "$PASOS/RegistroSalidasAdvisor-junta.java" "$PROYECTO/$PAQUETE/RegistroSalidasAdvisor.java"
  diferencia junta-diff "$DEL17/$PAQUETE/RegistroSalidasAdvisor.java" "$PAQUETE/RegistroSalidasAdvisor.java" \
    "diff <RegistroSalidasAdvisor.java del 17> $PAQUETE/RegistroSalidasAdvisor.java"
  arrancar servidor-junta "RegistroSalidasAdvisor también StreamAdvisor, que junta el flujo" ""
  marca_paso=$(ahora_ms)
  partes por-partes-junta partes-3 "$pregunta"
  salidas_del_registro registro-salidas-junta "$marca_paso"
  parar
  sin_modelo cap18-junta "Cap18Test con el RegistroSalidasAdvisor que junta el flujo" \
    -Dtest='Cap18Test#laPrimeraParteLlegaAntesQueLaUltima'
  informe primera-parte primera-parte-junta
  cp "$PROYECTO/$PAQUETE/RegistroSalidasAdvisor.java" "$tmp/RegistroSalidasAdvisor-junta.java"
  cp "$PASOS/RegistroSalidasAdvisor.java" "$PASOS/EnmascararDatosAdvisor.java" \
    "$PASOS/LimitePorMinuto.java" "$PROYECTO/$PAQUETE/"
  diferencia registro-diff "$tmp/RegistroSalidasAdvisor-junta.java" "$PAQUETE/RegistroSalidasAdvisor.java" \
    "diff <RegistroSalidasAdvisor.java que junta el flujo> $PAQUETE/RegistroSalidasAdvisor.java"
  diferencia enmascarar-diff "$DEL17/$PAQUETE/EnmascararDatosAdvisor.java" "$PAQUETE/EnmascararDatosAdvisor.java" \
    "diff <EnmascararDatosAdvisor.java del 17> $PAQUETE/EnmascararDatosAdvisor.java"
  diferencia limite-diff "$DEL17/$PAQUETE/LimitePorMinuto.java" "$PAQUETE/LimitePorMinuto.java" \
    "diff <LimitePorMinuto.java del 17> $PAQUETE/LimitePorMinuto.java"
  arrancar servidor-advisors "RegistroSalidasAdvisor, EnmascararDatosAdvisor y LimitePorMinuto también StreamAdvisor" ""
  marca_paso=$(ahora_ms)
  partes por-partes-advisors partes-4 "$pregunta"
  salidas_del_registro registro-salidas-advisors "$marca_paso"
  consulta salida-por-partes "jq '{etiqueta, modeloPedido, modeloServido, identificadorFechado, motivoParada, tokensEntrada, tokensSalida, respuesta}' <la salida por-partes más reciente de salidas/>" \
    sh -c "jq '{etiqueta, modeloPedido, modeloServido, identificadorFechado, motivoParada, tokensEntrada, tokensSalida, respuesta}' \"\$(ls -t \$(find salidas -name '*-por-partes-*.json') | head -1)\""
  consulta ultima-parte "de la última petición por partes de registro.jsonl: las partes con razonamiento y con texto, y la que trae el usage (medir.py ultima-parte)" \
    "${MEDIR[@]}" ultima-parte "$SALIDAS/registro.jsonl"
  metricas metricas-por-partes \
    "cliente=spring.ai.chat.client?tag=spring.ai.chat.client.stream:true" \
    "salida=gen_ai.client.token.usage?tag=gen_ai.token.type:output&tag=gen_ai.operation.name:chat"
  parar
  sin_modelo cap18 "Cap18Test entero, con los advisors propios también StreamAdvisor" -Dtest=Cap18Test
  informe por-partes por-partes
  informe advisors-en-el-flujo advisors-en-el-flujo
  informe primera-parte primera-parte
  informe observaciones observaciones-final
  informe cardinalidad cardinalidad-final
  echo

  echo "Qué recortar"
  cp "$PASOS/EnrutadorPeticiones.java" "$PROYECTO/$PAQUETE/"
  cp "$PASOS/application.properties" "$PROYECTO/$RECURSOS/"
  diferencia enrutado-diff "$DEL17/$PAQUETE/EnrutadorPeticiones.java" "$PAQUETE/EnrutadorPeticiones.java" \
    "diff <EnrutadorPeticiones.java del 17> $PAQUETE/EnrutadorPeticiones.java"
  diferencia propiedades-final-diff "$PASOS/application-sin-enrutado.properties" "$RECURSOS/application.properties" \
    "diff <application.properties de «Qué mide Spring AI»> $RECURSOS/application.properties"
  arrancar servidor-topk-4 "el estado final: topK 4 y la vista de 20 eventos" ""
  preguntas topk-4 "$tmp/topk-4"
  local tramo_topk_4=$tramo
  parar
  arrancar servidor-topk-2 "topK 2" "--asistente.documentos.top-k=2"
  preguntas topk-2 "$tmp/topk-2"
  local tramo_topk_2=$tramo
  parar
  consulta tabla-topk "de las cinco preguntas, los tokens de entrada y la cita esperada con topK 4 y con topK 2 (medir.py topk)" \
    "${MEDIR[@]}" topk "$SALIDAS/registro.jsonl" "$tramo_topk_4" "$tramo_topk_2" "$tmp/topk-4" "$tmp/topk-2" "$DOCUMENTOS/casos.json"
  consulta puesto-en-el-16 "git show $REF:ejemplos/cap16/informes/linea-base.txt | grep '^pregunta-' | grep -o 'frase [0-9]*' | sort | uniq -c (el puesto de la frase esperada entre los cuatro fragmentos recuperados, en la evaluación del 16)" \
    sh -c "git -C '$REPO' show '$REF:ejemplos/cap16/informes/linea-base.txt' | grep '^pregunta-' | grep -o 'frase [0-9]*' | sort | uniq -c"
  arrancar servidor-vista-2 "la vista de 2 eventos" "--asistente.conversaciones.ultimos-eventos=2"
  conversacion vista-2 raton-2
  local tramo_vista_2=$tramo
  parar
  consulta tabla-vista "los tokens de entrada de cada turno, con la vista de 20 eventos (los turnos de «Dónde se va el tiempo») y con la de 2 (medir.py vista)" \
    "${MEDIR[@]}" vista "$SALIDAS/registro.jsonl" "$tramo_vista_20" "$tramo_vista_2"
  arrancar servidor-enrutado "el enrutado con el segundo modelo, con diez reintentos" \
    "--asistente.enrutado.modelo=$SEGUNDO --spring.ai.openai.chat.max-retries=10"
  herramientas herramientas-segundo "el enrutado con $SEGUNDO" "$tmp/herramientas-segundo"
  local tramo_segundo=$tramo
  parar
  consulta tabla-enrutado "la llamada de enrutado de cada caso, con $MODELO (en «Tokens y coste») y con $SEGUNDO (medir.py enrutado)" \
    "${MEDIR[@]}" enrutado "$SALIDAS/registro.jsonl" "$tramo_herramientas" "$tramo_segundo" \
      "$tmp/herramientas" "$tmp/herramientas-segundo" "$DOCUMENTOS/casos.json"
  echo

  echo "Lo que decides"
  consulta cache-semantica "grep -n -B1 -A2 'semantic-cache' spring-ai-bom-2.1.1.pom (el de ~/.m2)" \
    grep -n -B1 -A2 'semantic-cache' "$BOM"
  echo

  echo "Lo que ha costado"
  sin_modelo verify "todas las pruebas sin red, con Cap18Test"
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
    echo "todo el guion, los tokens y la suma de usage.cost de cada respuesta"
    echo "(en las de por partes, el de su última parte), en dólares; las de cada"
    echo "tramo con nombre, y la diferencia de usage en $URL/key."
    echo
    "${MEDIR[@]}" gasto "$SALIDAS/registro.jsonl" "1:$(lineas_registro)"
    local t nombre desde_t hasta_t
    for t in "${tramos[@]}"; do
      IFS=: read -r nombre desde_t hasta_t <<< "$t"
      echo
      echo "$nombre (líneas $desde_t a $hasta_t de registro.jsonl):"
      if [[ "$hasta_t" -lt "$desde_t" ]]; then echo "  ninguna petición"; continue; fi
      "${MEDIR[@]}" gasto "$SALIDAS/registro.jsonl" "$desde_t:$hasta_t" | sed 's/^/  /'
    done
    echo
    echo "Coste estimado de todas las peticiones a $MODELO del guion con el"
    echo "precio de $DE_PAGO, sin llamarlo (medir.py coste):"
    "${MEDIR[@]}" coste "$SALIDAS/registro.jsonl" "1:$(lineas_registro)" "$tmp/precio.json" "$MODELO" | sed 's/^/  /'
    echo
    echo "usage de la clave: $uso_antes antes de la primera petición y $uso_despues al terminar"
    echo "Diferencia: $(python3 -c "print(f'{$uso_despues - $uso_antes:.10f}'.rstrip('0').rstrip('.'))") dólares"; } > "$fichero"
  guardado
  "${MEDIR[@]}" gasto "$SALIDAS/registro.jsonl" "1:$(lineas_registro)" | sed 's/^/  /'
  grep '^Diferencia' "$fichero" | sed 's/^/  /'
  if python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes > $TOPE else 1)"; then
    echo "El gasto pasa del tope de $TOPE dólares." >&2
    return 1
  fi
  echo "Pruebas de catalogo: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$ultimo_verify" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  # 2: ejemplos/cap18 todavía sin commit; 1: diferencias.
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
