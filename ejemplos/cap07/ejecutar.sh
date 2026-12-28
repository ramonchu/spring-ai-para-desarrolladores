#!/usr/bin/env bash
# ejemplos/cap07/ejecutar.sh — los pasos del capítulo 7 en el orden del
# texto: de H2 a PostgreSQL (el compose.yaml heredado, que no sirve para
# desarrollar; compose-desarrollo.yaml con postgres:18, que no tiene la
# extensión, con pgvector sin la etiqueta de Spring Boot y con ella); la
# tabla del almacén con Flyway (V5 sin CREATE EXTENSION, V5 entera, y los
# errores de dimensions, de schema-validation y de initialize-schema a la
# vez que Flyway); guardar un Document por producto y buscar con el
# VectorStore (con los metadatos en el texto del vector y sin ellos, con
# topK y con umbral de similitud); lo mismo en SQL con psql, el operador
# <=> y EXPLAIN; los datos tras borrar el contenedor; ./mvnw verify sin
# base, con Testcontainers y PostgresDePrueba, y el manual del teclado
# guardado entero como un Document más; y lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, Docker con Compose (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY, con
# créditos: el modelo de embeddings del libro, intfloat/multilingual-e5-large,
# es de pago (0,01 $ por millón de tokens). La clave no se escribe en ningún
# fichero: al terminar, el guion la busca en salidas/ y, si estuviera, las
# borra todas.
#
# Las imágenes fijadas por su huella tienen que estar ya en Docker (con
# docker pull): pgvector/pgvector:1.0.0-pg18@sha256:63e9cea0…,
# postgres@sha256:5bf055c7… y testcontainers/ryuk@sha256:7c1a8a9a…. El
# compose.yaml heredado pide postgres:18 por su etiqueta y construye
# catalogo:0.2 con su Dockerfile; Testcontainers pide
# testcontainers/ryuk:0.14.0 por su etiqueta. Si catalogo:0.2 no estaba,
# el guion la borra al terminar. Las etiquetas postgres:18 y
# testcontainers/ryuk:0.14.0 se quedan: con el almacén de containerd,
# docker image rm de la etiqueta borra también la imagen fijada por su
# huella (comprobado el 2026-12-24: hubo que bajarlas otra vez con docker
# pull <imagen>@sha256:…). El guion dice si apuntan a la huella fijada.
#
# Docker: el guion se para si ya hay contenedores, volúmenes o redes de los
# proyectos de Compose catalogo (el compose.yaml heredado, que toma el
# nombre de la carpeta) o catalogo-desarrollo (el name: de
# compose-desarrollo.yaml), porque los borra al terminar con docker compose
# down -v. Los contenedores de Testcontainers los borra Ryuk.
# ~/.testcontainers.properties de esta máquina apaga Ryuk; el guion lo
# enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector, y
# con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap07 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap06/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 6, no el árbol de trabajo. El manual del teclado se lee de
# ejemplos/documentos/manuales del mismo commit. Sobre esa copia aplica los
# pasos con las órdenes del texto (./mvnw spring-boot:run, docker compose,
# psql dentro del contenedor, curl, ./mvnw verify) y con los ficheros de
# pasos/, en este orden: pom-1.xml y application-1.properties (sin H2, con
# spring-boot-docker-compose y el starter de pgvector);
# compose-desarrollo-1.yaml (postgres:18 por su huella) y
# application-2.properties (spring.docker.compose.file);
# compose-desarrollo-2.yaml (pgvector, sin la etiqueta) y
# compose-desarrollo.yaml (con ella); V5__vectores-1.sql (sin CREATE
# EXTENSION), V5__vectores.sql y application-3.properties
# (spring.ai.vectorstore.pgvector.*); ProductosVectorizados-1.java y
# application-vectores.properties (el perfil vectores);
# application.properties (spring.ai.openai.embedding.metadata-mode=none);
# busqueda.sql y explain.sql (por psql, sin copiarlos a catalogo); pom.xml
# (las dependencias de Testcontainers), PostgresDePrueba.java,
# CatalogoApplicationTests.java, Cap03Test.java, Cap04Test.java,
# Cap05Test.java, EmbeddingsFalsos.java y Cap07Test.java; y
# ProductosVectorizados.java (un fichero como un Document más). No lee ni
# escribe ejemplos/cap07/catalogo. Al final compara OBRA/catalogo con
# ejemplos/cap07/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Maven no rehace
# ningún bloqueo de dependencias: las versiones salen del pom.xml y de los
# BOM de Spring Boot 4.2.1 y Spring AI 2.1.1.
#
# catalogo arranca como servidor web en el puerto PUERTO (por defecto
# 8080, por SERVER_PORT); el guion se para si está ocupado. Con el perfil
# vectores no abre ningún puerto: ProductosVectorizados escribe en la
# terminal y la aplicación termina. Las llamadas al proveedor pasan por
# registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y no sea intfloat/multilingual-e5-large, y guarda cada petición y
# su respuesta, sin la cabecera Authorization y con los vectores recortados
# a sus cuatro primeros números, en salidas/registro.jsonl. También la de
# curl que pide el vector de la pregunta para psql. Antes de la primera
# petición y al final lee el uso de la clave en /api/v1/key, y sale con
# error si ha subido más de TOPE dólares (por defecto 1, el límite que
# tiene además la propia clave del libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real; las ejecuciones de ./mvnw spring-boot:run, con
# el perfil vectores o sin él, y las de ./mvnw verify, además, en
# NN-nombre-recortada.txt, sin las líneas de Maven (la cabecera de cada
# recorte dice qué quita). Las órdenes psql llevan -T en docker compose
# exec porque el guion no tiene terminal; la cabecera da la orden del
# texto, sin -T. En los planes de EXPLAIN, el vector de la pregunta (1.024
# números) se cambia por '[…]'. Las rutas de OBRA se cambian por «…», la
# carpeta personal por «~» (también en las cabeceras) y el usuario de la
# máquina por «…». Lo que escribe en la terminal queda en
# salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap07}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
# Si no es el 8080, la cabecera de cada arranque lo dice: el registro de
# Tomcat da ese puerto.
puerto_web=""
[[ "$PUERTO" == 8080 ]] || puerto_web="SERVER_PORT=$PUERTO"
TOPE=${TOPE:-1}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
EMBEDDINGS=intfloat/multilingual-e5-large
EMBEDDINGS_FECHADO=intfloat/multilingual-e5-large-20251117
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
POSTGRES=postgres@sha256:5bf055c7e002b432aea71501b03b09c53097f68e4456a87529efb48637fae579
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/catalogo
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo
RECURSOS=src/main/resources
MIGRACIONES=src/main/resources/db/migration
DES=compose-desarrollo.yaml
MANUAL=../documentos/manuales/1-teclado.md   # desde catalogo
PREGUNTA="algo para escribir"
INSTALACION="¿Hay que instalar controladores para usar el teclado?"
ESPECIFICACIONES="¿El teclado KM-87 funciona por Bluetooth?"

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap07|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/catalogo frente a ejemplos/cap07/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap07/catalogo" 2>/dev/null; then
    echo "ejemplos/cap07/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap07/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap07/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap07/catalogo de $REF> …/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap07/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap07/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap07/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap07/catalogo de $REF: hay diferencias" \
      "(salidas/final-diff.txt)."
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
for programa in git curl jq python3 java lsof docker; do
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
for ruta in ejemplos/cap06/catalogo/pom.xml ejemplos/documentos/manuales/1-teclado.md; do
  if ! git -C "$REPO" cat-file -e "$REF:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
if lsof -nP -iTCP:"$PUERTO" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "El puerto $PUERTO está ocupado: lanza el guion con PUERTO=<otro libre>." >&2
  exit 1
fi
for imagen in "$PGVECTOR" "$POSTGRES" "$RYUK"; do
  docker image inspect "$imagen" >/dev/null 2>&1 ||
    { echo "Falta la imagen $imagen: descárgala con docker pull." >&2; exit 1; }
done
for proyecto in catalogo catalogo-desarrollo; do
  if [[ -n "$(docker ps -aq --filter "label=com.docker.compose.project=$proyecto")" ]] ||
     [[ -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$proyecto")" ]] ||
     [[ -n "$(docker network ls -q --filter "label=com.docker.compose.project=$proyecto")" ]]; then
    echo "Ya hay contenedores, volúmenes o redes del proyecto de Compose $proyecto:" >&2
    echo "no son de este guion, y los borraría al terminar." >&2
    exit 1
  fi
done
# Las etiquetas que pueden aparecer durante el guion, y si ya estaban.
habia_catalogo=$(docker image inspect catalogo:0.2 >/dev/null 2>&1 && echo sí || echo no)
habia_postgres=$(docker image inspect postgres:18 >/dev/null 2>&1 && echo sí || echo no)
habia_ryuk=$(docker image inspect testcontainers/ryuk:0.14.0 >/dev/null 2>&1 && echo sí || echo no)
DOCKER_HOST=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
export DOCKER_HOST

tmp=$(mktemp -d)
app=""
registro=""
log=""
arranques=0
parar_procesos() {  # catalogo y registro.py, si siguen vivos
  if [[ -n "$app" ]]; then kill -TERM -- -"$app" 2>/dev/null || true; fi
  if [[ -n "$registro" ]]; then kill -TERM -- -"$registro" 2>/dev/null || true; fi
}
limpiar_docker() {  # lo que deja el guion en Docker
  local i
  if [[ -d "$PROYECTO" ]]; then
    (cd "$PROYECTO" && DB_PASSWORD=x docker compose -p catalogo -f compose.yaml down -v \
      >/dev/null 2>&1 || true)
    if [[ -f "$PROYECTO/$DES" ]]; then
      (cd "$PROYECTO" && docker compose -f "$DES" down -v >/dev/null 2>&1 || true)
    fi
  fi
  [[ "$habia_catalogo" == sí ]] || docker image rm catalogo:0.2 >/dev/null 2>&1 || true
  # Ryuk se borra solo unos segundos después de que acabe Maven.
  for i in $(seq 30); do
    [[ -z "$(docker ps -aq --filter label=org.testcontainers=true)" ]] && break
    sleep 2
  done
}
trap 'parar_procesos; limpiar_docker; rm -rf "$tmp"' EXIT
mkdir -p "$SALIDAS"
rm -f "$SALIDAS"/*.txt "$SALIDAS"/*.jsonl
rm -rf "$OBRA"
mkdir -p "$OBRA"
n=0

# Las listas de modelos del día, para las cabeceras: no necesitan clave. El
# modelo de embeddings no sale en /models, sino con output_modalities.
curl -s "$URL/models" -o "$tmp/lista.json"
curl -s "$URL/models?output_modalities=embeddings" -o "$tmp/lista-embeddings.json"
hoy=$(jq -r --arg m "$MODELO" \
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista.json" | sed -n 1p)
hoy_embeddings=$(jq -r --arg m "$EMBEDDINGS" \
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista-embeddings.json" | sed -n 1p)
if [[ "$hoy_embeddings" == "no está" ]]; then
  echo "$EMBEDDINGS ya no está en $URL/models?output_modalities=embeddings." >&2
  exit 1
fi
jq -s '{data: (.[0].data + .[1].data)}' "$tmp/lista.json" "$tmp/lista-embeddings.json" \
  > "$tmp/listas.json"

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

# visto <desde>: lo que vio registro.py desde la línea <desde> de
# registro.jsonl: el modelo, los textos y las opciones del cuerpo, y de la
# respuesta, el modelo, los tokens, el coste, el origen y los vectores. Los
# saltos de línea de un texto se ven como \n.
visto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -r --slurpfile l "$tmp/listas.json" '
    "Petición que vio registro.py: \(.metodo) \(.ruta), HTTP \(.codigo), en \((.ms / 100 | round) / 10 | tostring | sub("\\."; ",")) s",
    (if .peticion then
      .peticion.model as $m |
      "  Modelo pedido: \($m)",
      "  Identificador fechado: \(([$l[0].data[] | select(.id == $m) | .canonical_slug] | first) // "no está en /api/v1/models")",
      "  Opciones del cuerpo: \([.peticion | to_entries[] | select(.key | IN("model", "input") | not) | "\(.key) \(.value)"] | if length == 0 then "ninguna" else join(", ") end)",
      (.peticion.input | if type == "array" then . else [.] end) as $t |
      "  Textos del cuerpo: \($t | length)",
      ($t[] | length as $n | gsub("\n"; "\\n") |
        "    «\(if $n > 100 then .[0:100] + "…» (\($n) caracteres)" else . + "»" end)")
     else empty end),
    ((.respuesta | fromjson?) as $r |
      if $r.data then
        "  Respuesta: modelo \($r.model), origen \($r.provider // "-"); \($r.data | length) \(if ($r.data | length) == 1 then "vector" else "vectores" end) de dimensión \($r.data[0].dimension); tokens: \($r.usage.prompt_tokens); coste: \($r.usage.cost)"
      elif $r.error then "  Error: \($r.error.message)"
      else empty end)'
}

# cabecera <orden> <resultado> <antes> [segundos]: la de cada paso que
# ejecuta; <resultado> es la línea del código de salida.
cabecera() {
  echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
  echo "Orden: $1"
  echo "$2"
  if [[ -n "${4:-}" ]]; then echo "Duración (date +%s, antes y después): $4 s"; fi
  if [[ "${PASO_MODELO:-}" == registro ]]; then
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - $3 + 1))"
    visto "$3"
  elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/catalogo y
# guarda su salida (también la de error) con la cabecera y el código.
# PASO_MODELO, si está, va a la cabecera; si es «registro», la cabecera
# lleva lo que vio registro.py durante el paso. PASO_FILTRO, si está, es un
# sed -E que se aplica a la salida.
paso() {
  local nombre=$1 orden=$2 codigo antes inicio segundos
  shift 2
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  inicio=$(date +%s)
  set +e
  (cd "$PROYECTO" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  segundos=$(($(date +%s) - inicio))
  if [[ -n "${PASO_FILTRO:-}" ]]; then
    sed -E "$PASO_FILTRO" "$tmp/salida" > "$tmp/salida.f" && mv "$tmp/salida.f" "$tmp/salida"
  fi
  {
    cabecera "$orden" "Código de salida: $codigo" "$antes" "${PASO_TIEMPO:+$segundos}"
    echo
    cat "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# arranque <nombre> <qué se ve> <argumentos de la aplicación o ""> [VAR=valor…]:
# ./mvnw spring-boot:run en segundo plano, como servidor web, hasta que
# arranca (y lo deja arrancado: arrancada=si) o termina con error
# (arrancada=no). Guarda el registro de Spring Boot hasta ese momento.
arranque() {
  local nombre=$1 que=$2 argumentos=$3 i antes orden codigo=""
  shift 3
  local maven=(./mvnw spring-boot:run)
  orden="./mvnw spring-boot:run"
  if [[ -n "$argumentos" ]]; then
    maven+=("-Dspring-boot.run.arguments=$argumentos")
    orden="$orden -Dspring-boot.run.arguments=$argumentos"
  fi
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  arranques=$((arranques + 1))
  log="$tmp/app-$arranques.log"
  set -m
  (cd "$PROYECTO" && exec env "$@" "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
    "PROVEEDOR_URL=$via" SERVER_PORT="$PUERTO" "${maven[@]}") > "$log" 2>&1 &
  app=$!
  set +m
  arrancada=no
  for i in $(seq 600); do
    if grep -q 'Started CatalogoApplication' "$log"; then arrancada=si; break; fi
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
    cabecera "$orden (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS, PROVEEDOR_URL=$via, registro.py${puerto_web:+, $puerto_web}; $que)" \
      "$([[ "$arrancada" == si ]] && echo "Resultado: arrancó (Started CatalogoApplication); el registro, hasta ese momento" || echo "Resultado: terminó sin arrancar, código de salida $codigo")" "$antes"
    echo
    cat "$log"
  } | recorta > "$fichero"
  printf '%-34s %s\n' "$(basename "$fichero" .txt)" \
    "$([[ "$arrancada" == si ]] && echo arranca || echo 'no arranca')"
  local completo=$fichero
  siguiente "$nombre-recortada"
  { echo "Recorte de $(basename "$completo"): el registro de Spring Boot sin la"
    echo "fecha, el proceso ni el hilo de cada línea, sin el dibujo de arranque,"
    echo "sin las líneas de Maven (salvo BUILD FAILURE), sin las de la pila de"
    echo "llamadas que empiezan por «at » y sin los pasos de la construcción de"
    echo "la imagen (las líneas que empiezan por #), cortadas a 240 caracteres."
    echo
    recorta < "$log" | sed '/^  \.   ____/,/:: Spring Boot ::/d' |
      grep -v -E '^\[(INFO|WARNING)\]|^\[ERROR\] [^B]|^\[ERROR\] *$|^[[:space:]]+at |^[[:space:]]+\.\.\. [0-9]+ (more|common frames omitted)$|DockerCli +: +#|DockerCli +: *$|^#[0-9]+ |^$' |
      sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+[+-][0-9:]+ +([A-Z]+) [0-9]+ --- \[catalogo\] \[[^]]*\] /\1 /' |
      cut -c1-240 || true; } > "$fichero"
  guardado
}

parar() {  # parar: detiene catalogo (Maven y la aplicación) y espera a que acaben
  local i
  [[ -n "$app" ]] || return 0
  kill -TERM -- -"$app" 2>/dev/null || true
  wait "$app" 2>/dev/null || true
  for i in $(seq 60); do
    kill -0 -- -"$app" 2>/dev/null || break
    sleep 1
  done
  app=""
  for i in $(seq 30); do
    lsof -nP -iTCP:"$PUERTO" -sTCP:LISTEN >/dev/null 2>&1 || return 0
    sleep 1
  done
}

# consulta <nombre> <orden del texto> <orden…>: una orden que no pasa por
# Maven, en OBRA/catalogo, con su cabecera y su código de salida.
consulta() {
  local nombre=$1 orden=$2 codigo
  shift 2
  siguiente "$nombre"
  set +e
  (cd "$PROYECTO" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "Código de salida: $codigo"
    echo
    if [[ -n "${PASO_FILTRO:-}" ]]; then sed -E "$PASO_FILTRO" "$tmp/salida"; else cat "$tmp/salida"; fi
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
}

# psql_en <nombre> <SQL o orden de psql>: psql dentro del contenedor.
psql_en() {
  local comillas='"'
  [[ "$2" == *'"'* ]] && comillas="'"
  consulta "$1" "docker compose -f $DES exec db psql -U catalogo -c $comillas$2$comillas" \
    docker compose -f "$DES" exec -T db psql -U catalogo -c "$2"
}

# vectores <nombre> <qué se ve> [argumentos de la aplicación]: ./mvnw
# spring-boot:run con el perfil vectores, por registro.py, y su recorte sin
# las líneas de Maven.
vectores() {
  local nombre=$1 que=$2 argumentos=${3:-} orden completo
  local maven=(./mvnw spring-boot:run -Dspring-boot.run.profiles=vectores)
  orden="./mvnw spring-boot:run -Dspring-boot.run.profiles=vectores"
  if [[ -n "$argumentos" ]]; then
    maven+=("-Dspring-boot.run.arguments=$argumentos")
    orden="$orden \"-Dspring-boot.run.arguments=$argumentos\""
  fi
  orden="$orden (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS; PROVEEDOR_URL=$via, registro.py, que reenvía a $URL; $que)"
  PASO_MODELO=registro paso "$nombre" "$orden" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
    "${maven[@]}"
  completo=$(anterior 0)
  siguiente "$nombre-recortada"
  { echo "Recorte de $(basename "$completo"): lo que escribe la aplicación, sin"
    echo "las líneas de Maven ([INFO], [WARNING], [ERROR]) ni las de la pila de"
    echo "llamadas que empiezan por «at »."
    echo
    recorta < "$tmp/salida" |
      grep -v -E '^\[(INFO|WARNING|ERROR)\]' | grep -v -E '^[[:space:]]+at ' |
      grep -v -E '^[[:space:]]+\.\.\. [0-9]+ more$' || true; } > "$fichero"
  guardado
}

corte() {  # corte <fichero>: Surefire, Testcontainers y el resultado de Maven
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time)|Ryuk started|Creating container for image|Container is started|Failed to configure a DataSource' "$1" |
    sed -E 's/^[0-9T:.+-]+ +INFO [0-9]+ --- \[catalogo\] \[ *main\] /    /' | cut -c1-240 || true
}

# verificar <nombre> <qué>: ./mvnw verify sin modelo, con su tiempo y su recorte.
verificar() {
  local completo
  PASO_TIEMPO=si PASO_MODELO="sin modelo: ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL" \
    paso "$1" "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $2)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso),"
    echo "la causa de los errores de contexto y el resultado de Maven, cortadas a"
    echo "240 caracteres."
    echo; corte "$completo"; } > "$fichero"
  guardado
}

# gasto <desde>: peticiones, tokens y coste de las respuestas que vio
# registro.py desde la línea <desde>, por modelo pedido.
gasto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" | python3 -c '
import json, sys
from collections import Counter
modelos = {}
for linea in sys.stdin:
    r = json.loads(linea)
    if r["metodo"] != "POST":
        continue
    m = modelos.setdefault(r["peticion"]["model"], [0, 0, 0.0, Counter()])
    m[0] += 1
    m[3][r["codigo"]] += 1
    try:
        uso = json.loads(r["respuesta"]).get("usage") or {}
    except ValueError:
        uso = {}
    m[1] += uso.get("prompt_tokens") or 0
    m[2] += uso.get("cost") or 0
for modelo, (n, tokens, coste, codigos) in modelos.items():
    http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(codigos.items()))
    peticiones = "petición" if n == 1 else "peticiones"
    dolares = f"{coste:.10f}".rstrip("0").rstrip(".")
    print(f"{modelo}: {n} {peticiones} ({http}); {tokens} tokens; "
          f"usage.cost sumado: {dolares}")
'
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
  echo "Pasos del capítulo 7 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de embeddings: $EMBEDDINGS ($hoy_embeddings)"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy_embeddings" == "$EMBEDDINGS_FECHADO" ]] || echo "Aviso: $EMBEDDINGS sirve hoy $hoy_embeddings, no $EMBEDDINGS_FECHADO."
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap06/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Etiquetas antes del guion: catalogo:0.2 $habia_catalogo, postgres:18 $habia_postgres, testcontainers/ryuk:0.14.0 $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i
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

  echo "El catalogo del capítulo 6"
  git -C "$REPO" archive "$REF" ejemplos/cap06/catalogo ejemplos/documentos/manuales \
    | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap06/catalogo" "$OBRA/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/manuales" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap06/catalogo ejemplos/documentos/manuales,"
    echo "copiados a catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find catalogo documentos -type f | sort):"
    (cd "$OBRA" && find catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  echo

  echo "De H2 a PostgreSQL con pgvector"
  cp "$PASOS/pom-1.xml" "$PROYECTO/pom.xml"
  cp "$PASOS/application-1.properties" "$PROYECTO/$RECURSOS/application.properties"
  arranque compose-heredado "sin spring.docker.compose.file: el compose.yaml heredado, sin DB_PASSWORD" "" \
    -u DB_PASSWORD
  parar
  arranque compose-heredado-contrasena "el compose.yaml heredado con DB_PASSWORD=catalogo" "" \
    DB_PASSWORD=catalogo
  parar
  # Docker crea config-local, vacía, para montarla en el contenedor de
  # catalogo; no es de catalogo y se borra (rmdir solo borra si está vacía).
  consulta compose-heredado-limpiar "docker compose ps -a; docker compose down -v (sin DB_PASSWORD); ls -d config-local; rmdir config-local" \
    sh -c 'env -u DB_PASSWORD docker compose ps -a; echo; env -u DB_PASSWORD docker compose down -v; echo; ls -d config-local && rmdir config-local'
  siguiente imagenes-heredado
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: docker image inspect, de las dos imágenes que dejó el compose.yaml heredado"
    echo
    huella postgres:18 "$POSTGRES"
    docker image inspect catalogo:0.2 --format 'catalogo:0.2: {{.Id}}, creada {{.Created}}' 2>&1; } > "$fichero"
  guardado
  cp "$PASOS/compose-desarrollo-1.yaml" "$PROYECTO/$DES"
  cp "$PASOS/application-2.properties" "$PROYECTO/$RECURSOS/application.properties"
  arranque postgres18 "compose-desarrollo.yaml con postgres:18 por su huella" ""
  if [[ "$arrancada" == si ]]; then
    consulta productos "curl -s localhost:$PUERTO/productos | jq -c '.[]'" \
      sh -c "curl -s localhost:$PUERTO/productos | jq -c '.[]'"
    consulta postgres18-ps "docker compose -f $DES ps" docker compose -f "$DES" ps
    psql_en postgres18-extension "CREATE EXTENSION vector"
  fi
  parar
  cp "$PASOS/compose-desarrollo-2.yaml" "$PROYECTO/$DES"
  arranque pgvector-sin-etiqueta "compose-desarrollo.yaml con pgvector por su huella, sin la etiqueta org.springframework.boot.service-connection" ""
  parar
  cp "$PASOS/compose-desarrollo.yaml" "$PROYECTO/$DES"
  arranque pgvector "compose-desarrollo.yaml con pgvector y la etiqueta" ""
  if [[ "$arrancada" == si ]]; then
    psql_en pgvector-extension "SELECT name, default_version, installed_version FROM pg_available_extensions WHERE name = 'vector'"
  fi
  parar
  consulta parada "docker compose -f $DES ps -a (después de parar catalogo)" \
    docker compose -f "$DES" ps -a
  echo

  echo "La tabla del almacén, con Flyway"
  cp "$PASOS/V5__vectores-1.sql" "$PROYECTO/$MIGRACIONES/V5__vectores.sql"
  arranque v5-sin-extension "V5__vectores.sql sin CREATE EXTENSION" ""
  parar
  cp "$PASOS/V5__vectores.sql" "$PROYECTO/$MIGRACIONES/V5__vectores.sql"
  cp "$PASOS/application-3.properties" "$PROYECTO/$RECURSOS/application.properties"
  arranque v5 "V5__vectores.sql entera y spring.ai.vectorstore.pgvector.*" ""
  parar
  arranque dimensiones "dimensions=1536, la que toma PgVectorStore si no la sabe" \
    "--spring.ai.vectorstore.pgvector.dimensions=1536"
  parar
  arranque validacion "content-field-name=contenido: una columna que la tabla no tiene" \
    "--spring.ai.vectorstore.pgvector.content-field-name=contenido"
  parar
  arranque initialize-schema "initialize-schema=true con Flyway" \
    "--spring.ai.vectorstore.pgvector.initialize-schema=true"
  if [[ "$arrancada" == si ]]; then
    psql_en extensiones '\dx'
    psql_en quitar-extensiones 'DROP EXTENSION hstore, "uuid-ossp"'
  fi
  parar
  echo

  echo "Guardar y buscar con el VectorStore"
  cp "$PASOS/ProductosVectorizados-1.java" "$PROYECTO/$ASISTENTE/ProductosVectorizados.java"
  cp "$PASOS/application-vectores.properties" "$PROYECTO/$RECURSOS/"
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'"
  vectores guardar "guardar: un Document por producto, con los metadatos en el texto del vector"
  vectores buscar "buscar «${PREGUNTA}»" "'$PREGUNTA'"
  cp "$PASOS/application.properties" "$PROYECTO/$RECURSOS/application.properties"
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  psql_en vaciar "TRUNCATE vector_store"
  vectores guardar-sin-metadatos "guardar con spring.ai.openai.embedding.metadata-mode=none"
  vectores buscar-sin-metadatos "buscar «${PREGUNTA}»" "'$PREGUNTA'"
  vectores buscar-topk "buscar con asistente.vectores.top-k=2" \
    "--asistente.vectores.top-k=2 '$PREGUNTA'"
  vectores buscar-umbral "buscar con asistente.vectores.umbral=0.82" \
    "--asistente.vectores.umbral=0.82 '$PREGUNTA'"
  echo

  echo "Lo mismo en SQL"
  psql_en tabla '\d vector_store'
  psql_en filas "SELECT id, content, metadata FROM vector_store ORDER BY (metadata->>'producto_id')::int"
  PASO_MODELO=registro paso vector-pregunta \
    "curl -s $URL/embeddings -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" -H 'Content-Type: application/json' -d '{\"model\": \"$EMBEDDINGS\", \"input\": \"$PREGUNTA\"}' | jq -c '.data[0].embedding' > pregunta.txt; y de pregunta.txt, jq length y sus primeros 80 caracteres (por $via, registro.py)" \
    sh -c "curl -s '$via/embeddings' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" -H 'Content-Type: application/json' -d '{\"model\": \"$EMBEDDINGS\", \"input\": \"$PREGUNTA\"}' | jq -c '.data[0].embedding' > pregunta.txt && jq length pregunta.txt && head -c 80 pregunta.txt && echo '…'"
  consulta busqueda-sql "docker compose -f $DES exec db psql -U catalogo -v pregunta=\"\$(cat pregunta.txt)\" -f - < busqueda.sql" \
    sh -c "docker compose -f '$DES' exec -T db psql -U catalogo -v pregunta=\"\$(cat pregunta.txt)\" -f - < '$PASOS/busqueda.sql'"
  PASO_FILTRO="s/'\\[[^]]{40,}\\]'/'[…]'/g" \
    consulta explain "docker compose -f $DES exec db psql -U catalogo -At -v pregunta=\"\$(cat pregunta.txt)\" -f - < explain.sql (el vector, cambiado por '[…]')" \
    sh -c "docker compose -f '$DES' exec -T db psql -U catalogo -At -v pregunta=\"\$(cat pregunta.txt)\" -f - < '$PASOS/explain.sql'"
  rm -f "$PROYECTO/pregunta.txt"
  consulta borrar-contenedor "docker compose -f $DES down (sin -v: el volumen se queda)" \
    sh -c "docker compose -f '$DES' down; echo; docker volume ls --filter label=com.docker.compose.project=catalogo-desarrollo"
  vectores buscar-tras-borrar "buscar «${PREGUNTA}» con un contenedor nuevo sobre el mismo volumen" "'$PREGUNTA'"
  echo

  echo "Probar con Testcontainers"
  verificar verify-sin-base "las pruebas del 6, sin H2 y sin PostgreSQL"
  cp "$PASOS/pom.xml" "$PROYECTO/pom.xml"
  cp "$PASOS/PostgresDePrueba.java" "$PASOS/CatalogoApplicationTests.java" "$PROYECTO/$PRUEBAS/"
  cp "$PASOS/Cap03Test.java" "$PASOS/Cap04Test.java" "$PASOS/Cap05Test.java" \
    "$PASOS/EmbeddingsFalsos.java" "$PASOS/Cap07Test.java" "$PROYECTO/$PRUEBAS/asistente/"
  verificar verify "con PostgresDePrueba y Cap07Test"
  cp "$PASOS/ProductosVectorizados.java" "$PROYECTO/$ASISTENTE/"
  vectores manual "el manual del teclado como un Document más y dos preguntas sobre él" \
    "$MANUAL '$INSTALACION' '$ESPECIFICACIONES'"
  verificar verify-final "el estado en que el capítulo deja catalogo"
  echo

  echo "Lo que ha costado"
  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  # /api/v1/key puede tardar unos segundos en sumar las últimas peticiones.
  for i in $(seq 12); do
    uso_despues=$(uso_clave)
    [[ "$uso_despues" != "$uso_antes" ]] && break
    sleep 10
  done
  sleep 20
  uso_despues=$(uso_clave)
  consulta clave-despues "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'"
  siguiente coste
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "De salidas/registro.jsonl, por modelo pedido: las peticiones a /embeddings"
    echo "de todo el guion, los tokens de entrada y la suma de usage.cost de cada"
    echo "respuesta, en dólares; y la diferencia de usage en $URL/key."
    echo
    gasto 1
    echo
    echo "usage de la clave: $uso_antes antes de la primera petición y $uso_despues al terminar"
    echo "Diferencia: $(python3 -c "print(f'{$uso_despues - $uso_antes:.10f}'.rstrip('0').rstrip('.'))") dólares"; } > "$fichero"
  guardado
  sed -n '6,$p' "$fichero" | sed 's/^/  /'
  if python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes > $TOPE else 1)"; then
    echo "El gasto pasa del tope de $TOPE dólares." >&2
    return 1
  fi
  echo "Pruebas por defecto: $(grep -h -E '^\[INFO\] Tests run:' "$SALIDAS"/*-verify-final.txt | tail -1 | sed 's/^\[INFO\] //')"
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  comparar || true
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=${PIPESTATUS[0]}
set -e
recorta < "$tmp/terminal.txt" > "$SALIDAS/terminal.txt"

if grep -rqF -- "$OPENROUTER_API_KEY" "$SALIDAS"; then
  rm -f "$SALIDAS"/*.txt "$SALIDAS"/*.jsonl
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
