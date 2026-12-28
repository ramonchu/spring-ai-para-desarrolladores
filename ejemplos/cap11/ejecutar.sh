#!/usr/bin/env bash
# ejemplos/cap11/ejecutar.sh — los pasos del capítulo 11 en el orden del
# texto: el almacén como lo deja el capítulo 10 (los 33 fragmentos); el
# modelo no recuerda (ConversacionController con POST
# /asistente/conversaciones/{id}/mensajes y ConversacionService todavía sin
# memoria: la conversación de cuatro turnos sobre el ratón, con «¿Y la
# garantía?» en el tercero); una sesión por conversación
# (spring-ai-starter-model-session-jdbc en el pom.xml, la sesión en memoria
# con SesionesEnMemoria y SessionAdvisors en ConversacionService: los
# cuatro turnos, la pregunta de seguimiento en otra conversación y un
# identificador compartido por dos usuarios); en PostgreSQL (V7__memoria.sql,
# initialize-schema apagado y ConversacionesCaducadas: dos turnos, la
# aplicación reiniciada, los otros dos, las tablas y las filas con psql, y
# una conversación que caduca a los 30 segundos); memoria y RAG juntos (el
# RAG del 9 con el orden cambiado, en su orden, y con la pregunta reescrita
# con CompressionQueryTransformer); lo que cuesta recordar (los tokens turno
# a turno, el recorte de la vista con EventFilter.lastN, uno demasiado
# corto, y «¿Cuánto cuesta el teclado?» con el precio en /productos/1);
# ./mvnw verify del estado final con Cap11Test, y lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, Docker con Compose (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY, con
# créditos: el modelo de embeddings del libro, intfloat/multilingual-e5-large,
# es de pago (0,01 $ por millón de tokens); el de chat,
# nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el límite
# diario de peticiones (40 en este guion: cada turno con la pregunta
# reescrita son dos). La clave no se escribe en ningún fichero: al
# terminar, el guion la busca en salidas/ y, si estuviera, las borra todas.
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
# compose-desarrollo.yaml), porque los borra al terminar con docker compose
# down -v. Los contenedores de Testcontainers los borra Ryuk.
# ~/.testcontainers.properties de esta máquina apaga Ryuk; el guion lo
# enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector, y
# con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap11 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap10/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 10, no el árbol de trabajo. Va a OBRA/cap11/catalogo, y los
# manuales, las políticas y preguntas.json de ejemplos/documentos del mismo
# commit, a OBRA/documentos (asistente.documentos.carpeta, ../../documentos
# desde catalogo). El almacén empieza vacío (un volumen nuevo) y se llena
# con una ingesta, que deja las 33 filas con las que termina el 10. Sobre
# esa copia aplica los pasos con las órdenes del texto (./mvnw
# spring-boot:run, docker compose, psql dentro del contenedor, curl, ./mvnw
# verify) y con los ficheros de pasos/, en este orden:
# ConversacionController.java y ConversacionService-1.java; pom.xml,
# SesionesEnMemoria.java y ConversacionService-2.java; V7__memoria.sql,
# ConversacionesCaducadas.java, dos líneas de application.properties y el
# borrado de SesionesEnMemoria.java; DocumentosService.java y
# ConversacionService-orden.java; ConversacionService-3.java;
# reescribir-pregunta.st y ConversacionService-4.java;
# ConversacionService.java y una línea más de application.properties;
# ModeloFalso.java y Cap11Test.java. No lee ni escribe
# ejemplos/cap11/catalogo. Al final compara OBRA/cap11/catalogo con
# ejemplos/cap11/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Maven no rehace ningún
# bloqueo de dependencias: la que añade el capítulo,
# spring-ai-starter-model-session-jdbc, va sin versión (la pone
# spring-ai-bom 2.1.1) y está en pom.xml.
#
# catalogo arranca como servidor web en el puerto PUERTO (por defecto
# 8080, por SERVER_PORT); el guion se para si está ocupado. Con el perfil
# ingesta no abre ningún puerto: IngestaDemo escribe en la terminal y la
# aplicación termina. Las llamadas al proveedor pasan por registro.py, en
# 127.0.0.1, que las reenvía a https://openrouter.ai sin cambiar ruta,
# cuerpo ni clave, corta cualquier modelo que no acabe en :free y no sea
# intfloat/multilingual-e5-large, y guarda cada petición y su respuesta,
# sin la cabecera Authorization y con los vectores recortados a sus cuatro
# primeros números, en salidas/registro.jsonl. Antes de la primera
# petición y al final lee el uso de la clave en /api/v1/key, y sale con
# error si ha subido más de TOPE dólares (por defecto 1, el límite que
# tiene además la propia clave del libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real; las ejecuciones de ./mvnw spring-boot:run, con
# un perfil o sin él, y las de ./mvnw verify, además, en
# NN-nombre-recortada.txt, sin las líneas de Maven (la cabecera de cada
# recorte dice qué quita). Cada mensaje de una conversación lleva en la
# cabecera el identificador de la conversación, el turno y lo que vio
# registro.py: la petición al modelo de embeddings con su texto y cada
# petición al de chat con sus mensajes. NN-tokens-*.txt resume los tokens
# de cada turno de una conversación, de registro.jsonl. Lo que guarda
# RegistroSalidasAdvisor (una carpeta salidas/AAAA-MM-DD/ dentro de
# catalogo, también en las pruebas) se copia al terminar a
# salidas/registro-salidas/. Las órdenes psql llevan -T en docker compose
# exec porque el guion no tiene terminal; la cabecera da la orden del
# texto, sin -T. Las rutas de OBRA se cambian por «…», la carpeta personal
# por «~» (también en las cabeceras) y el usuario de la máquina por «…». Lo
# que escribe en la terminal queda en salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap11}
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
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/cap11/catalogo
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo
RECURSOS=src/main/resources
DES=compose-desarrollo.yaml
CUENTA="SELECT count(*) FROM vector_store"
# La conversación del capítulo, cuatro turnos sobre el ratón: solo el
# primero nombra el producto.
TURNOS=("¿Cuánto dura la pila del ratón?" "¿Y cómo sé que se está acabando?"
  "¿Y la garantía?" "¿Y cuánto pesa?")
# Dos usuarios inventados con el mismo identificador de conversación.
LUCIA="Soy Lucía y compré el teclado mecánico. ¿Cómo se limpia?"
MARCOS="Soy Marcos. ¿Me recuerdas qué producto compré?"
TECLADO="¿Cuánto cuesta el teclado?"

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap11|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap11/catalogo frente a ejemplos/cap11/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap11/catalogo" 2>/dev/null; then
    echo "ejemplos/cap11/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap11/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap11/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap11/catalogo de $REF> …/cap11/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap11/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap11/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap11/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap11/catalogo de $REF: hay diferencias" \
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
for ruta in ejemplos/cap10/catalogo/pom.xml ejemplos/documentos/manuales/1-teclado.md \
    ejemplos/documentos/politicas/garantia.md ejemplos/documentos/preguntas.json; do
  if ! git -C "$REPO" cat-file -e "$REF:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
if lsof -nP -iTCP:"$PUERTO" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "El puerto $PUERTO está ocupado: lanza el guion con PUERTO=<otro libre>." >&2
  exit 1
fi
for imagen in "$PGVECTOR" "$RYUK"; do
  docker image inspect "$imagen" >/dev/null 2>&1 ||
    { echo "Falta la imagen $imagen: descárgala con docker pull." >&2; exit 1; }
done
proyecto=catalogo-desarrollo
if [[ -n "$(docker ps -aq --filter "label=com.docker.compose.project=$proyecto")" ]] ||
   [[ -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$proyecto")" ]] ||
   [[ -n "$(docker network ls -q --filter "label=com.docker.compose.project=$proyecto")" ]]; then
  echo "Ya hay contenedores, volúmenes o redes del proyecto de Compose $proyecto:" >&2
  echo "no son de este guion, y los borraría al terminar." >&2
  exit 1
fi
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
  if [[ -f "$PROYECTO/$DES" ]]; then
    (cd "$PROYECTO" && docker compose -f "$DES" down -v >/dev/null 2>&1 || true)
  fi
  # Ryuk se borra solo unos segundos después de que acabe Maven.
  for i in $(seq 30); do
    [[ -z "$(docker ps -aq --filter label=org.testcontainers=true)" ]] && break
    sleep 2
  done
}
trap 'parar_procesos; limpiar_docker; rm -rf "$tmp"' EXIT
mkdir -p "$SALIDAS"
rm -f "$SALIDAS"/*.txt "$SALIDAS"/*.jsonl
rm -rf "$SALIDAS/registro-salidas"
rm -rf "$OBRA"
mkdir -p "$OBRA/cap11"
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
if [[ "$hoy" == "no está" ]]; then
  echo "$MODELO ya no está en $URL/models." >&2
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

segundos() {  # segundos <s con punto>: con un decimal y coma
  awk -v x="$1" 'BEGIN { printf "%.1f", x }' | tr . ,
}

# visto <desde>: lo que vio registro.py desde la línea <desde> de
# registro.jsonl. De /embeddings, el modelo, los textos y, de la respuesta,
# el modelo, los tokens y el coste; de /chat/completions, el modelo, las
# opciones, cada mensaje con sus caracteres y su primera línea (el mensaje
# entero lo guarda RegistroSalidasAdvisor: pasos registro-*), y de la
# respuesta, finish_reason, los tokens, el coste y el contenido. Los saltos
# de línea de un texto se ven como \n.
visto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -r --slurpfile l "$tmp/listas.json" '
    "Petición que vio registro.py: \(.metodo) \(.ruta), HTTP \(.codigo), en \((.ms / 100 | round) / 10 | tostring | sub("\\."; ",")) s",
    (if .peticion then
      .peticion.model as $m |
      "  Modelo pedido: \($m)",
      "  Identificador fechado: \(([$l[0].data[] | select(.id == $m) | .canonical_slug] | first) // "no está en /api/v1/models")",
      (if .peticion.input then
        (.peticion.input | if type == "array" then . else [.] end) as $t |
        "  Textos del cuerpo: \($t | length)",
        ($t[] | length as $n | gsub("\n"; "\\n") |
          "    «\(if $n > 100 then .[0:100] + "…» (\($n) caracteres)" else . + "»" end)")
       else
        "  Opciones del cuerpo: \([.peticion | to_entries[] | select(.key | IN("max_tokens", "max_completion_tokens", "temperature", "seed")) | "\(.key) \(.value)"] | if length == 0 then "ninguna" else join(", ") end)",
        "  Mensajes del cuerpo: \(.peticion.messages | length)",
        (.peticion.messages[] | (.content | if type == "string" then . else tostring end) as $c |
          "    \(.role), \($c | length) caracteres: «\($c | split("\n")[0] | if length > 90 then .[0:90] + "…" else . end)»")
       end)
     else empty end),
    ((.respuesta | fromjson?) as $r |
      if $r.data then
        "  Respuesta: modelo \($r.model), origen \($r.provider // "-"); \($r.data | length) \(if ($r.data | length) == 1 then "vector" else "vectores" end) de dimensión \($r.data[0].dimension); tokens: \($r.usage.prompt_tokens); coste: \($r.usage.cost)"
      elif $r.choices then
        "  Respuesta: modelo \($r.model), origen \($r.provider // "-"); finish_reason: \($r.choices[0].finish_reason); tokens: \($r.usage.prompt_tokens) de entrada, \($r.usage.completion_tokens) de salida (\($r.usage.completion_tokens_details.reasoning_tokens // 0) de razonamiento); coste: \($r.usage.cost)",
        "  Contenido de la respuesta: \($r.choices[0].message.content // "null" | gsub("\n"; "\\n"))"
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
  elif [[ "${PASO_MODELO:-}" == resumen ]]; then
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - $3 + 1)), por modelo pedido:"
    gasto "$3" | sed 's/^/  /'
  elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/cap11/catalogo
# y guarda su salida (también la de error) con la cabecera y el código.
# PASO_MODELO, si está, va a la cabecera; si es «registro», la cabecera
# lleva lo que vio registro.py durante el paso, y si es «resumen», sus
# peticiones contadas por modelo.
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
  {
    cabecera "$orden" "Código de salida: $codigo" "$antes" "${PASO_TIEMPO:+$segundos}"
    echo
    cat "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# arranque <nombre> <qué se ve> <argumentos de la aplicación o "">:
# ./mvnw spring-boot:run en segundo plano, como servidor web, hasta que
# arranca (y lo deja arrancado: arrancada=si) o termina con error
# (arrancada=no). Guarda el registro de Spring Boot hasta ese momento.
arranque() {
  local nombre=$1 que=$2 argumentos=$3 i antes orden codigo=""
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
  (cd "$PROYECTO" && exec env "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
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
    echo "sin las líneas de Maven (salvo BUILD FAILURE) y sin las de la pila de"
    echo "llamadas que empiezan por «at », cortadas a 240 caracteres."
    echo
    recorta < "$log" | sed '/^  \.   ____/,/:: Spring Boot ::/d' |
      grep -v -E '^\[(INFO|WARNING)\]|^\[ERROR\] [^B]|^\[ERROR\] *$|^[[:space:]]+at |^[[:space:]]+\.\.\. [0-9]+ (more|common frames omitted)$|^$' |
      sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+[+-][0-9:]+ +([A-Z]+) [0-9]+ --- \[catalogo\] \[[^]]*\] /\1 /' |
      cut -c1-240 || true; } > "$fichero"
  guardado
  [[ "$arrancada" == si ]]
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
# Maven, en OBRA/cap11/catalogo, con su cabecera y su código de salida.
consulta() {
  local nombre=$1 orden=$2 codigo antes
  shift 2
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  set +e
  (cd "$PROYECTO" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  {
    cabecera "$orden" "Código de salida: $codigo" "$antes"
    echo
    cat "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
}

# psql_en <nombre> <SQL>: psql dentro del contenedor.
psql_en() {
  consulta "$1" "docker compose -f $DES exec db psql -U catalogo -c \"$2\"" \
    docker compose -f "$DES" exec -T db psql -U catalogo -c "$2"
}

# perfil <perfil> <nombre> <qué se ve> [argumentos de la aplicación]:
# ./mvnw spring-boot:run con ese perfil, por registro.py, y su recorte sin
# las líneas de Maven.
perfil() {
  local perfil=$1 nombre=$2 que=$3 argumentos=${4:-} orden completo
  local maven=(./mvnw spring-boot:run "-Dspring-boot.run.profiles=$perfil")
  orden="./mvnw spring-boot:run -Dspring-boot.run.profiles=$perfil"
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
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time)|Ryuk started|Creating container for image|Container is started' "$1" |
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
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso)"
    echo "y el resultado de Maven, cortadas a 240 caracteres."
    echo; corte "$completo"; } > "$fichero"
  guardado
}

# gasto <desde>: por modelo pedido, las peticiones POST que vio registro.py
# desde la línea <desde>, con sus códigos HTTP, los textos (de
# /embeddings), los tokens de entrada y de salida y la suma de usage.cost.
gasto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" | python3 -c '
import json, sys
from collections import Counter
modelos = {}
for linea in sys.stdin:
    r = json.loads(linea)
    if r["metodo"] != "POST":
        continue
    m = modelos.setdefault(r["peticion"]["model"], [0, 0, 0, 0, 0.0, Counter()])
    m[0] += 1
    entrada = r["peticion"].get("input")
    if entrada is not None:
        m[1] += len(entrada) if isinstance(entrada, list) else 1
    m[5][r["codigo"]] += 1
    try:
        uso = json.loads(r["respuesta"]).get("usage") or {}
    except ValueError:
        uso = {}
    m[2] += uso.get("prompt_tokens") or 0
    m[3] += uso.get("completion_tokens") or 0
    m[4] += uso.get("cost") or 0
for modelo, (n, textos, entrada, salida, coste, codigos) in modelos.items():
    http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(codigos.items()))
    peticiones = "petición" if n == 1 else "peticiones"
    dolares = f"{coste:.10f}".rstrip("0").rstrip(".")
    textos = f" con {textos} textos" if textos else ""
    salida = f", {salida} de salida" if salida else ""
    print(f"{modelo}: {n} {peticiones} ({http}){textos}; "
          f"tokens: {entrada} de entrada{salida}; usage.cost sumado: {dolares}")
'
}

# psql_sql <nombre> <qué hace> <fichero .sql>: psql dentro del contenedor
# con las consultas del fichero, que la cabecera copia entero.
psql_sql() {
  local nombre=$1 que=$2 sql=$3 codigo antes
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  set +e
  (cd "$PROYECTO" && docker compose -f "$DES" exec -T db psql -U catalogo -f - < "$sql") \
    > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  {
    cabecera "docker compose -f $DES exec db psql -U catalogo -f - ($que), con:" \
      "Código de salida: $codigo" "$antes"
    echo
    sed 's/^/    /' "$sql"
    echo
    cat "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
}

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}
# mensaje <nombre> <id> <turno> <texto>: POST del mensaje a la conversación
# <id>, con el código HTTP, el tiempo, lo que vio registro.py y la
# respuesta (el JSON, con jq si lo es). Apunta en $tmp/turnos.tsv las líneas
# de registro.jsonl del turno, para tokens.
mensaje() {
  local nombre=$1 id=$2 turno=$3 texto=$4 antes medida http seg orden ruta
  ruta="/asistente/conversaciones/$id/mensajes"
  orden="curl -s localhost:$PUERTO$ruta -H 'Content-Type: text/plain' -d '$texto'"
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/respuesta"
  medida=$(curl -s "localhost:$PUERTO$ruta" --max-time 1800 \
    -H 'Content-Type: text/plain' -d "$texto" \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(segundos "${medida#* }")
  printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$turno" "$texto" "$antes" \
    "$(lineas_registro)" >> "$tmp/turnos.tsv"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "Conversación: $id, turno $turno"
    echo "catalogo: OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS; PROVEEDOR_URL=$via (registro.py, que reenvía a $URL)"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1))"
    visto "$antes"
    echo
    if [[ -f "$tmp/respuesta" ]]; then
      jq . "$tmp/respuesta" 2>/dev/null || { cat "$tmp/respuesta"; echo; }
    fi
  } | recorta > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (cat "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

# conversacion <prefijo> <id> <desde> <hasta>: los turnos <desde> a <hasta>
# de TURNOS en la conversación <id>, uno por paso.
conversacion() {
  local prefijo=$1 id=$2 i
  for i in $(seq "$3" "$4"); do
    mensaje "$prefijo-$i" "$id" "$i" "${TURNOS[$((i - 1))]}"
  done
}

# registrada <nombre> <etiqueta>: el último fichero que escribió
# RegistroSalidasAdvisor con esa etiqueta, con cada mensaje entero, el
# formato cortado a 80 caracteres, los tokens y la respuesta.
registrada() {
  local relativo
  relativo=$(cd "$PROYECTO" && ls salidas/*/*-"$2"-*.json | sort | tail -1)
  siguiente "$1"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: $relativo (RegistroSalidasAdvisor; entero, en salidas/registro-salidas/)"
    echo "Orden: jq -r '\"modelo: \\(.modeloServido) (\\(.identificadorFechado)); tokens: \\(.tokensEntrada) de entrada, \\(.tokensSalida) de salida; motivo de parada: \\(.motivoParada)\", (.mensajes[] | \"--- \\(.tipo), \\(.texto | length) caracteres\", .texto), \"--- formato, \\(.formato // \"\" | length) caracteres\", (.formato // \"\" | .[0:80]), \"--- respuesta\", .respuesta' $relativo"
    echo
    jq -r '"modelo: \(.modeloServido) (\(.identificadorFechado)); tokens: \(.tokensEntrada) de entrada, \(.tokensSalida) de salida; motivo de parada: \(.motivoParada)",
      (.mensajes[] | "--- \(.tipo), \(.texto | length) caracteres", .texto),
      "--- formato, \(.formato // "" | length) caracteres", (.formato // "" | .[0:80]),
      "--- respuesta", .respuesta' "$PROYECTO/$relativo"
  } > "$fichero"
  guardado
}

# tokens <nombre> <qué> <id>…: de registro.jsonl, por turno de cada
# conversación, las llamadas al proveedor con sus mensajes y sus tokens.
tokens() {
  local nombre=$1 que=$2
  shift 2
  siguiente "$nombre"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "De salidas/registro.jsonl: $que."
    echo "Por turno, cada petición al proveedor, con los mensajes que llevaba"
    echo "(las de chat) y los tokens de su usage (prompt_tokens de entrada;"
    echo "completion_tokens de salida, con los de razonamiento entre"
    echo "paréntesis). Reescritura es la llamada de CompressionQueryTransformer;"
    echo "respuesta, la de la pregunta."
    echo
    python3 - "$tmp/turnos.tsv" "$SALIDAS/registro.jsonl" "$@" <<'PY'
import json, sys
turnos, registro, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
lineas = open(registro, encoding="utf-8").read().splitlines()
filas = [l.split("\t") for l in open(turnos, encoding="utf-8").read().splitlines()]
for id_ in ids:
    print(f"Conversación {id_}")
    print(f"{'Turno':<6}{'Llamada':<13}{'Mensajes':>9}{'Entrada':>9}{'Salida':>8}  (razonamiento)")
    total = 0
    for conv, turno, texto, desde, hasta in filas:
        if conv != id_:
            continue
        print(f"{turno:<6}«{texto}»")
        for l in lineas[int(desde) - 1:int(hasta)]:
            r = json.loads(l)
            if r["metodo"] != "POST":
                continue
            try:
                uso = json.loads(r["respuesta"]).get("usage") or {}
            except ValueError:
                uso = {}
            entrada = uso.get("prompt_tokens") or 0
            if "input" in r["peticion"]:
                print(f"{'':<6}{'embeddings':<13}{'-':>9}{entrada:>9}{'-':>8}")
                continue
            mensajes = r["peticion"]["messages"]
            ultimo = mensajes[-1]["content"] if mensajes else ""
            tipo = ("reescritura" if str(ultimo).startswith("Reescribe el último")
                    else "respuesta")
            salida = uso.get("completion_tokens") or 0
            razon = (uso.get("completion_tokens_details") or {}).get("reasoning_tokens") or 0
            total += entrada
            print(f"{'':<6}{tipo:<13}{len(mensajes):>9}{entrada:>9}{salida:>8}  ({razon})")
    print(f"Tokens de entrada de chat, sumados: {total}")
    print()
PY
  } > "$fichero"
  guardado
}

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 11 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de embeddings: $EMBEDDINGS ($hoy_embeddings)"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy_embeddings" == "$EMBEDDINGS_FECHADO" ]] || echo "Aviso: $EMBEDDINGS sirve hoy $hoy_embeddings, no $EMBEDDINGS_FECHADO."
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap10/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i
  uso_antes=$(uso_clave)
  : > "$tmp/turnos.tsv"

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

  echo "El catalogo y el almacén del capítulo 10"
  git -C "$REPO" archive "$REF" ejemplos/cap10/catalogo ejemplos/documentos/manuales \
    ejemplos/documentos/politicas ejemplos/documentos/preguntas.json | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap10/catalogo" "$OBRA/cap11/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/manuales" "$tmp/ejemplos/documentos/politicas" \
    "$tmp/ejemplos/documentos/preguntas.json" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap10/catalogo ejemplos/documentos/manuales"
    echo "ejemplos/documentos/politicas ejemplos/documentos/preguntas.json, copiados a"
    echo "cap11/catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap11/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap11/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  # El PostgreSQL de desarrollo, levantado aparte: Spring Boot no lo para al
  # terminar cada ejecución, y psql lo encuentra.
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  perfil ingesta ingerir "la ingesta del 8, sobre un almacén vacío" "ingerir"
  psql_en cuenta "$CUENTA"
  echo

  echo "El modelo no recuerda"
  cp "$PASOS/ConversacionController.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/ConversacionService-1.java" "$PROYECTO/$ASISTENTE/ConversacionService.java"
  arranque servidor-sin-memoria "ConversacionService sin memoria" ""
  conversacion sin-memoria raton-1 1 4
  parar
  echo

  echo "Una sesión por conversación"
  cp "$PASOS/pom.xml" "$PROYECTO/"
  cp "$PASOS/SesionesEnMemoria.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/ConversacionService-2.java" "$PROYECTO/$ASISTENTE/ConversacionService.java"
  arranque servidor-sesion "SessionAdvisors; la sesión en memoria, con SesionesEnMemoria" ""
  conversacion sesion raton-2 1 4
  registrada sesion-registrada conversacion
  mensaje otra-conversacion raton-3 1 "${TURNOS[2]}"
  mensaje compartida-lucia tienda 1 "$LUCIA"
  mensaje compartida-marcos tienda 2 "$MARCOS"
  parar
  echo

  echo "En PostgreSQL"
  rm "$PROYECTO/$ASISTENTE/SesionesEnMemoria.java"
  cp "$PASOS/V7__memoria.sql" "$PROYECTO/$RECURSOS/db/migration/"
  cp "$PASOS/ConversacionesCaducadas.java" "$PROYECTO/$ASISTENTE/"
  printf '\n%s\n%s\n' "spring.ai.session.repository.jdbc.initialize-schema=never" \
    "asistente.conversaciones.limpieza=PT1H" >> "$PROYECTO/$RECURSOS/application.properties"
  arranque servidor-postgresql "JdbcSessionRepository; Flyway aplica V7__memoria.sql al arrancar" ""
  conversacion postgresql raton-4 1 2
  parar
  arranque servidor-reiniciado "la misma aplicación, reiniciada" ""
  conversacion postgresql raton-4 3 4
  psql_en tablas "\\dt ai_*"
  psql_en migraciones "SELECT version, description, success FROM flyway_schema_history ORDER BY installed_rank"
  psql_en sesiones "SELECT id, created_at, expires_at, event_version FROM ai_session ORDER BY created_at"
  cat > "$tmp/eventos.sql" <<'SQL'
SELECT seq, message_type, length(message_content) AS caracteres,
       left(replace(message_content, E'\n', ' '), 50) AS principio
FROM ai_session_event
WHERE session_id = 'raton-4'
ORDER BY seq;
SELECT session_id, count(*) AS eventos
FROM ai_session_event
GROUP BY session_id
ORDER BY session_id;
SQL
  psql_sql eventos "los eventos de raton-4 y cuántos tiene cada conversación" "$tmp/eventos.sql"
  parar
  # Una conversación que caduca a los 30 segundos, con la limpieza cada 5.
  local caducidad
  arranque servidor-caducidad "time-to-live de 30 segundos y limpieza cada 5" \
    "--spring.ai.session.time-to-live=30s --asistente.conversaciones.limpieza=PT5S"
  caducidad=$(basename "$(anterior 1)")
  mensaje caduca caduca-1 1 "${TURNOS[0]}"
  psql_en caduca-antes "SELECT id, created_at, expires_at FROM ai_session WHERE id = 'caduca-1'"
  sleep 40
  psql_en caduca-despues "SELECT count(*) FROM ai_session_event WHERE session_id = 'caduca-1'"
  siguiente limpieza
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Del registro de la aplicación arrancada en $caducidad, las líneas"
    echo "de ConversacionesCaducadas (grep ConversacionesCaducadas), sin la fecha, el"
    echo "proceso ni el hilo."
    echo
    grep ConversacionesCaducadas "$log" | recorta |
      sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+[+-][0-9:]+ +([A-Z]+) [0-9]+ --- \[catalogo\] \[[^]]*\] /\1 /' || true
  } > "$fichero"
  guardado
  parar
  echo

  echo "Memoria y RAG juntos"
  cp "$PASOS/DocumentosService.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/ConversacionService-orden.java" "$PROYECTO/$ASISTENTE/ConversacionService.java"
  arranque servidor-orden "el RAG del 9 antes que los advisors de la sesión" ""
  conversacion orden orden-1 1 2
  registrada orden-registrada conversacion
  parar
  cp "$PASOS/ConversacionService-3.java" "$PROYECTO/$ASISTENTE/ConversacionService.java"
  arranque servidor-rag "el RAG del 9 después de los advisors de la sesión" ""
  conversacion rag raton-5 1 4
  cat > "$tmp/guardado.sql" <<'SQL'
SELECT session_id, seq, message_type, length(message_content) AS caracteres,
       left(replace(message_content, E'\n', ' '), 40) AS principio
FROM ai_session_event
WHERE session_id IN ('orden-1', 'raton-5') AND message_type = 'USER'
ORDER BY session_id, seq;
SQL
  psql_sql guardado "qué mensaje del usuario guarda la sesión con cada orden" "$tmp/guardado.sql"
  parar
  cp "$PASOS/reescribir-pregunta.st" "$PROYECTO/$RECURSOS/prompts/"
  cp "$PASOS/ConversacionService-4.java" "$PROYECTO/$ASISTENTE/ConversacionService.java"
  arranque servidor-reescritura "con CompressionQueryTransformer y reescribir-pregunta.st" ""
  conversacion reescritura raton-6 1 4
  registrada reescritura-registrada reescritura
  registrada respuesta-registrada conversacion
  parar
  echo

  echo "Lo que cuesta recordar"
  tokens tokens "sin memoria, con memoria, con el RAG y con la pregunta reescrita" \
    raton-1 raton-2 raton-5 raton-6
  cp "$PASOS/ConversacionService.java" "$PROYECTO/$ASISTENTE/"
  printf '%s\n' "asistente.conversaciones.ultimos-eventos=20" \
    >> "$PROYECTO/$RECURSOS/application.properties"
  arranque servidor-recorte "un recorte de la vista de dos eventos" \
    "--asistente.conversaciones.ultimos-eventos=2"
  conversacion recorte raton-7 1 4
  parar
  tokens tokens-recorte "con un recorte de la vista de dos eventos" raton-7
  arranque servidor "el estado final" ""
  mensaje teclado teclado-1 1 "$TECLADO"
  consulta producto "curl -s localhost:$PUERTO/productos/1 | jq" \
    sh -c "curl -s localhost:$PUERTO/productos/1 | jq"
  parar
  echo

  echo "El estado final"
  cp "$PASOS/ModeloFalso.java" "$PASOS/Cap11Test.java" "$PROYECTO/$PRUEBAS/asistente/"
  verificar verify "con Cap11Test"
  echo

  echo "Lo que ha costado"
  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  mkdir -p "$SALIDAS/registro-salidas"
  if [[ -d "$PROYECTO/salidas" ]]; then
    cp -R "$PROYECTO/salidas/." "$SALIDAS/registro-salidas/"
    rm -rf "$PROYECTO/salidas"
  fi
  echo "Salidas de RegistroSalidasAdvisor: $(find "$SALIDAS/registro-salidas" -name '*.json' | wc -l | tr -d ' '), copiadas a salidas/registro-salidas/"
  # /api/v1/key tarda en sumar las últimas peticiones: espera hasta 5 min a
  # que la diferencia llegue a la suma de usage.cost de registro.py.
  local suma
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
    echo "todo el guion, los textos que llevaban las de /embeddings, los tokens"
    echo "y la suma de usage.cost de cada respuesta, en dólares; y la"
    echo "diferencia de usage en $URL/key."
    echo
    gasto 1
    echo
    echo "usage de la clave: $uso_antes antes de la primera petición y $uso_despues al terminar"
    echo "Diferencia: $(python3 -c "print(f'{$uso_despues - $uso_antes:.10f}'.rstrip('0').rstrip('.'))") dólares"; } > "$fichero"
  guardado
  sed -n '7,$p' "$fichero" | sed 's/^/  /'
  if python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes > $TOPE else 1)"; then
    echo "El gasto pasa del tope de $TOPE dólares." >&2
    return 1
  fi
  echo "Pruebas por defecto: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$(ls "$SALIDAS"/[0-9][0-9]-verify.txt | tail -1)" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  comparar || true
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=${PIPESTATUS[0]}
set -e
recorta < "$tmp/terminal.txt" > "$SALIDAS/terminal.txt"

if grep -rqF -- "$OPENROUTER_API_KEY" "$SALIDAS"; then
  rm -rf "$SALIDAS"/*.txt "$SALIDAS"/*.jsonl "$SALIDAS/registro-salidas"
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
