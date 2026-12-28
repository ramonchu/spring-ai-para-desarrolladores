#!/usr/bin/env bash
# ejemplos/cap09/ejecutar.sh — los pasos del capítulo 9 en el orden del
# texto: el almacén como lo deja el capítulo 8 (los 33 fragmentos), la
# búsqueda que devuelve los fragmentos del KM-87 y la pregunta del 5, que
# sigue sin respuesta; el RAG en una línea (QuestionAnswerAdvisor, con su
# configuración por defecto), el prompt aumentado que guarda el registro
# de salidas y el error de la pregunta sin fuente; montarlo por piezas
# (RetrievalAugmentationAdvisor, VectorStoreDocumentRetriever con topK,
# umbral y filtro, y ContextualQueryAugmenter), las distancias con las que
# se elige el umbral, la pregunta sin fuente con el umbral y el error del
# umbral demasiado alto; citar la fuente (Respuesta y Cita,
# responder-con-citas.st), las tres preguntas de preguntas.json y
# ./mvnw verify con el error de la cita que no se recuperó (Cap09Test, con
# ModeloFalso); cuando no hay fuente (emptyContextPromptTemplate), la
# pregunta sin fuente con su «no lo sé» y el cierre del KM-78; ./mvnw
# verify con Cap09Test entero, y lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, Docker con Compose (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY, con
# créditos: el modelo de embeddings del libro, intfloat/multilingual-e5-large,
# es de pago (0,01 $ por millón de tokens); el de chat,
# nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el límite
# diario de peticiones. La clave no se escribe en ningún fichero: al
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
# El proyecto se rehace en OBRA (por defecto .prueba/cap09 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap08/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 8, no el árbol de trabajo. Va a OBRA/cap09/catalogo, y los
# manuales y las políticas de ejemplos/documentos del mismo commit, a
# OBRA/documentos (asistente.documentos.carpeta, ../../documentos desde
# catalogo, como en el 8). Las preguntas salen de
# ejemplos/documentos/preguntas.json del mismo commit. El almacén empieza
# vacío (un volumen nuevo) y se llena con una ingesta, que deja las 33
# filas con las que termina el 8. Sobre esa copia aplica los pasos con las
# órdenes del texto (./mvnw spring-boot:run, docker compose, psql dentro
# del contenedor, curl, ./mvnw verify) y con los ficheros de pasos/, en
# este orden: pom-1.xml (spring-ai-vector-store-advisor),
# DocumentosService-1.java y DocumentosController-1.java; pom.xml
# (spring-ai-rag), DocumentosService-2.java, DocumentosController-2.java y
# application.properties (asistente.documentos.top-k y .umbral); Cita.java,
# Respuesta.java, CitaNoRecuperada.java, DocumentosService-3.java,
# DocumentosController.java, responder-con-citas.st y Cap09Test-1.java;
# DocumentosService.java, sin-fuente.st y Cap09Test.java. No lee ni
# escribe ejemplos/cap09/catalogo. Al final compara OBRA/cap09/catalogo
# con ejemplos/cap09/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Maven no rehace
# ningún bloqueo de dependencias: las versiones de los dos artefactos
# nuevos salen del BOM de Spring AI 2.1.1, sin versión en el pom.xml.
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
# recorte dice qué quita). Lo que guarda RegistroSalidasAdvisor (una
# carpeta salidas/AAAA-MM-DD/ dentro de catalogo) se copia al terminar a
# salidas/registro-salidas/, y los pasos registro-* enseñan el fichero de
# la pregunta anterior con sus mensajes enteros. Las órdenes psql llevan
# -T en docker compose exec porque el guion no tiene terminal; la cabecera
# da la orden del texto, sin -T. Las rutas de OBRA se cambian por «…», la
# carpeta personal por «~» (también en las cabeceras) y el usuario de la
# máquina por «…». Lo que escribe en la terminal queda en
# salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap09}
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
PROYECTO=$OBRA/cap09/catalogo
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo
RECURSOS=src/main/resources
DES=compose-desarrollo.yaml
CUENTA="SELECT count(*) FROM vector_store"
# La pregunta del capítulo 5 sobre el KM-87 (ejemplos/cap05/salidas/49).
KM87_5="¿Qué dice el manual del teclado sobre el KM-87?"
# La pregunta sin respuesta en el corpus: ningún manual ni política da un
# horario (el guion lo comprueba con grep), y la única hora del corpus es
# la de salida de los pedidos de envios.md.
SIN_FUENTE="¿Cuál es el horario de atención al cliente?"
HORARIO_GREP="horari|atenci"
FABRICA="¿Cómo vuelvo a la configuración de fábrica?"
KM78="¿El KM-78 tiene Bluetooth?"
UMBRAL_ALTO=0.9
# Las tres de preguntas.json: una de manual, una de política y una de
# política con cifra, por su documento y su sección.
SELECCION='.[] | select(
  (.documento == "manuales/1-teclado.md" and .seccion == "Especificaciones") or
  (.documento == "politicas/garantia.md" and (.pregunta | startswith("¿Quién paga"))) or
  (.documento == "politicas/envios.md" and .seccion == "Precio del envío")) | .pregunta'

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap09|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap09/catalogo frente a ejemplos/cap09/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap09/catalogo" 2>/dev/null; then
    echo "ejemplos/cap09/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap09/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap09/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap09/catalogo de $REF> …/cap09/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap09/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap09/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap09/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap09/catalogo de $REF: hay diferencias" \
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
for ruta in ejemplos/cap08/catalogo/pom.xml ejemplos/documentos/manuales/1-teclado.md \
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
mkdir -p "$OBRA/cap09"
n=0

# Las tres preguntas de preguntas.json, del commit REF.
git -C "$REPO" show "$REF:ejemplos/documentos/preguntas.json" > "$tmp/preguntas.json"
PREGUNTAS=()
while IFS= read -r p; do PREGUNTAS+=("$p"); done < <(jq -r "$SELECCION" "$tmp/preguntas.json")
if [[ ${#PREGUNTAS[@]} -ne 3 ]]; then
  echo "preguntas.json no da las tres preguntas del capítulo (da ${#PREGUNTAS[@]})." >&2
  exit 1
fi
MANUAL=${PREGUNTAS[0]}
POLITICA=${PREGUNTAS[1]}
CIFRA=${PREGUNTAS[2]}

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
  elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/cap09/catalogo
# y guarda su salida (también la de error) con la cabecera y el código.
# PASO_MODELO, si está, va a la cabecera; si es «registro», la cabecera
# lleva lo que vio registro.py durante el paso.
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
# Maven, en OBRA/cap09/catalogo, con su cabecera y su código de salida.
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

# pregunta <nombre> <ruta> <parámetro> <texto> [producto]: curl a catalogo,
# con el código HTTP, el tiempo, lo que vio registro.py y la respuesta (el
# JSON, con jq si lo es).
pregunta() {
  local nombre=$1 ruta=$2 parametro=$3 texto=$4 producto=${5:-} antes medida http seg orden
  local datos=(--data-urlencode "$parametro=$texto")
  orden="curl -s -G localhost:$PUERTO$ruta --data-urlencode '$parametro=$texto'"
  if [[ -n "$producto" ]]; then
    datos+=(--data-urlencode "producto=$producto")
    orden="$orden --data-urlencode 'producto=$producto'"
  fi
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/respuesta"
  medida=$(curl -s -G "localhost:$PUERTO$ruta" --max-time 1800 "${datos[@]}" \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(segundos "${medida#* }")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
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

documentos() {  # documentos <nombre> <pregunta> [producto]
  pregunta "$1" /asistente/documentos pregunta "$2" "${3:-}"
}

# registrada <nombre>: el fichero que escribió RegistroSalidasAdvisor en la
# última pregunta, con cada mensaje entero, el formato cortado a 80
# caracteres, los tokens y la respuesta.
registrada() {
  local relativo
  relativo=$(cd "$PROYECTO" && ls salidas/*/*-documentos-*.json | sort | tail -1)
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

# respuestas_mvc <nombre>: de la última salida de ./mvnw verify, cada
# petición de Cap09Test que escribe MockMvcResultHandlers.print(): sus
# parámetros, la excepción que resolvió el controlador, el código y el
# cuerpo de la respuesta.
respuestas_mvc() {
  local completo
  completo=$(anterior 1)
  siguiente "$1"
  { echo "De $(basename "$completo"): las peticiones de Cap09Test, con las líneas"
    echo "Parameters, Type (de Resolved Exception), Status y Body de lo que"
    echo "escribe MockMvcResultHandlers.print(), en el orden en que corrieron."
    echo
    sed -n '/Running com\.ejemplo\.catalogo\.asistente\.Cap09Test/,/Tests run:.*in com\.ejemplo\.catalogo\.asistente\.Cap09Test/p' "$completo" |
      awk '/^MockHttpServletRequest:/ { print "---"; next }
        /^Resolved Exception:/ { exc = 1; next }
        exc && /^ +Type = / { print; exc = 0; next }
        /^ +(Parameters|Status|Body) = / { print }'; } > "$fichero"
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
  echo "Pasos del capítulo 9 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de embeddings: $EMBEDDINGS ($hoy_embeddings)"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy_embeddings" == "$EMBEDDINGS_FECHADO" ]] || echo "Aviso: $EMBEDDINGS sirve hoy $hoy_embeddings, no $EMBEDDINGS_FECHADO."
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap08/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Preguntas de preguntas.json: «${MANUAL}», «${POLITICA}» y «${CIFRA}»"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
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

  echo "El catalogo y el almacén del capítulo 8"
  git -C "$REPO" archive "$REF" ejemplos/cap08/catalogo ejemplos/documentos/manuales \
    ejemplos/documentos/politicas | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap08/catalogo" "$OBRA/cap09/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/manuales" "$tmp/ejemplos/documentos/politicas" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap08/catalogo ejemplos/documentos/manuales"
    echo "ejemplos/documentos/politicas, copiados a cap09/catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap09/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap09/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'"
  # El PostgreSQL de desarrollo, levantado aparte: Spring Boot no lo para al
  # terminar cada ejecución, y psql lo encuentra.
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  perfil ingesta ingerir "la ingesta del 8, sobre un almacén vacío" "ingerir"
  psql_en cuenta "$CUENTA"
  perfil ingesta buscar-km87 "lo que devuelve la búsqueda del 8 para la pregunta del 5" \
    "buscar '$KM87_5'"
  arranque servidor-8 "catalogo como lo deja el 8, para GET /asistente/pregunta" ""
  pregunta pregunta-km87 /asistente/pregunta texto "$KM87_5"
  parar
  echo

  echo "El RAG en una línea"
  cp "$PASOS/pom-1.xml" "$PROYECTO/pom.xml"
  cp "$PASOS/DocumentosService-1.java" "$PROYECTO/$ASISTENTE/DocumentosService.java"
  cp "$PASOS/DocumentosController-1.java" "$PROYECTO/$ASISTENTE/DocumentosController.java"
  arranque servidor-qa "con QuestionAnswerAdvisor, su configuración por defecto" ""
  documentos qa-km87 "$KM87_5"
  registrada qa-km87-registrada
  documentos qa-sin-fuente "$SIN_FUENTE"
  registrada qa-sin-fuente-registrada
  parar
  echo

  echo "Montarlo por piezas"
  cp "$PASOS/pom.xml" "$PROYECTO/pom.xml"
  cp "$PASOS/DocumentosService-2.java" "$PROYECTO/$ASISTENTE/DocumentosService.java"
  cp "$PASOS/DocumentosController-2.java" "$PROYECTO/$ASISTENTE/DocumentosController.java"
  cp "$PASOS/application.properties" "$PROYECTO/$RECURSOS/application.properties"
  # El umbral se elige con las distancias: las de las preguntas del
  # capítulo, y la del primer fragmento de cada una de las treinta.
  perfil ingesta distancias "las distancias de las preguntas del capítulo, con topK 6" \
    "--asistente.vectores.top-k=6 buscar '$KM87_5' '$MANUAL' '$POLITICA' '$CIFRA' '$SIN_FUENTE' '$KM78'"
  local treinta=() p
  while IFS= read -r p; do treinta+=("'$p'"); done < <(jq -r '.[].pregunta' "$tmp/preguntas.json")
  perfil ingesta distancias-30 "el primer fragmento de cada pregunta de preguntas.json, con topK 1" \
    "--asistente.vectores.top-k=1 buscar ${treinta[*]}"
  consulta sin-fuente-grep "grep -r -i -E '$HORARIO_GREP' ../../documentos/manuales ../../documentos/politicas" \
    grep -r -i -E "$HORARIO_GREP" ../../documentos/manuales ../../documentos/politicas
  arranque servidor-rag "con RetrievalAugmentationAdvisor, topK 4 y umbral 0.80" ""
  documentos rag-km87 "$KM87_5"
  documentos rag-fabrica-producto "$FABRICA" 1
  registrada rag-fabrica-producto-registrada
  documentos rag-sin-fuente "$SIN_FUENTE"
  registrada rag-sin-fuente-registrada
  parar
  arranque servidor-umbral-alto "con asistente.documentos.umbral=$UMBRAL_ALTO" \
    "--asistente.documentos.umbral=$UMBRAL_ALTO"
  documentos umbral-alto "$POLITICA"
  registrada umbral-alto-registrada
  parar
  echo

  echo "Citar la fuente"
  cp "$PASOS/Cita.java" "$PASOS/Respuesta.java" "$PASOS/CitaNoRecuperada.java" \
    "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/DocumentosService-3.java" "$PROYECTO/$ASISTENTE/DocumentosService.java"
  cp "$PASOS/DocumentosController.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/responder-con-citas.st" "$PROYECTO/$RECURSOS/prompts/"
  arranque servidor-citas "con Respuesta, Cita y responder-con-citas.st" ""
  documentos citas-manual "$MANUAL"
  registrada citas-manual-registrada
  documentos citas-politica "$POLITICA"
  documentos citas-cifra "$CIFRA"
  parar
  cp "$PASOS/Cap09Test-1.java" "$PROYECTO/$PRUEBAS/asistente/Cap09Test.java"
  verificar verify-citas "con Cap09Test: la cita de un fragmento recuperado y la que no"
  respuestas_mvc verify-citas-respuestas
  echo

  echo "Cuando no hay fuente"
  cp "$PASOS/DocumentosService.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/sin-fuente.st" "$PROYECTO/$RECURSOS/prompts/"
  arranque servidor-final "con emptyContextPromptTemplate (sin-fuente.st)" ""
  documentos sin-fuente "$SIN_FUENTE"
  registrada sin-fuente-registrada
  documentos km78 "$KM78"
  registrada km78-registrada
  parar
  cp "$PASOS/Cap09Test.java" "$PROYECTO/$PRUEBAS/asistente/"
  verificar verify "con Cap09Test entero"
  respuestas_mvc verify-respuestas
  echo

  echo "Lo que ha costado"
  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  mkdir -p "$SALIDAS/registro-salidas"
  cp -R "$PROYECTO/salidas/." "$SALIDAS/registro-salidas/"
  rm -rf "$PROYECTO/salidas"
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
  consulta clave-despues "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'"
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
  echo "Pruebas por defecto: $(grep -h -E '^\[INFO\] Tests run:' "$SALIDAS"/*-verify.txt | tail -1 | sed 's/^\[INFO\] //')"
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
