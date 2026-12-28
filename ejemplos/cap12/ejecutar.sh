#!/usr/bin/env bash
# ejemplos/cap12/ejecutar.sh — los pasos del capítulo 12 en el orden del
# texto: una herramienta es un método (ProductoRepository con dos consultas
# derivadas, HerramientasCatalogo con las cuatro herramientas de lectura,
# LlamadasAdvisor, RespuestaPeticion, PeticionesService y
# PeticionesController con POST /asistente/peticiones: «¿Cuánto cuesta el
# teclado?», el esquema JSON de los parámetros que llega al proveedor y la
# misma petición con returnDirect en buscarPorNombre); ver el intercambio
# («¿Qué puedo comprar con 50 euros?» con lo que guarda el registro de
# salidas en cada vuelta, antes y después de que RegistroSalidasAdvisor
# guarde las llamadas y los resultados; varias llamadas en una respuesta,
# con parallel-tool-calls sin fijar y en false); cuando la herramienta
# falla (un id que no existe, con throw-exception-on-error en false, el
# valor por defecto, y en true; los modelos gratuitos de /api/v1/models y
# si anuncian herramientas); la descripción es el contrato (las diez
# peticiones de documentos/peticiones.json con Cap12PeticionesTest, con
# dos descripciones ambiguas y con las de HerramientasCatalogo, y «Da de
# alta la webcam de este correo» con el correo 01, y GET /productos);
# ./mvnw verify del estado final con Cap12Test, y lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, Docker con Compose (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY. El modelo de
# chat, nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el
# límite diario de peticiones (unas 60 en este guion: una por vuelta del
# bucle de herramientas). Ningún paso llama al modelo de embeddings: el
# almacén no se llena, porque nada del capítulo lo lee; catalogo arranca
# con MODELO_EMBEDDINGS porque su configuración lo pide. La clave no se
# escribe en ningún fichero: al terminar, el guion la busca en salidas/
# y, si estuviera, las borra todas.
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
# El proyecto se rehace en OBRA (por defecto .prueba/cap12 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap11/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 11, no el árbol de trabajo. Va a OBRA/cap12/catalogo, y los
# correos de ejemplos/documentos del mismo commit, a OBRA/documentos
# (asistente.documentos.carpeta, ../../documentos desde catalogo), con
# peticiones.json, que añade este capítulo, del árbol de trabajo (su
# sha256, en la salida de la copia). El PostgreSQL de desarrollo empieza
# vacío (un volumen nuevo) y Flyway lo deja con los cinco productos de V2 a
# V4. Sobre esa copia aplica los pasos con las órdenes del texto (./mvnw
# spring-boot:run, docker compose, curl, ./mvnw verify) y con los ficheros
# de pasos/, en este orden: ProductoRepository.java,
# HerramientasCatalogo.java, LlamadasAdvisor.java, RespuestaPeticion.java,
# PeticionesService.java y PeticionesController.java;
# HerramientasCatalogo-directa.java, y de nuevo HerramientasCatalogo.java;
# RegistroSalidasAdvisor.java; Cap12PeticionesTest.java,
# HerramientasCatalogo-ambigua.java, y de nuevo HerramientasCatalogo.java;
# ModeloFalso.java y Cap12Test.java. No lee ni escribe
# ejemplos/cap12/catalogo. Al final compara OBRA/cap12/catalogo con
# ejemplos/cap12/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Maven no rehace ningún
# bloqueo de dependencias: el capítulo no añade ninguna (@Tool está en
# spring-ai-model, que llega con el starter de OpenAI).
#
# catalogo arranca como servidor web en el puerto PUERTO (por defecto
# 8080, por SERVER_PORT); el guion se para si está ocupado. Las llamadas
# al proveedor pasan por registro.py, en 127.0.0.1, que las reenvía a
# https://openrouter.ai sin cambiar ruta, cuerpo ni clave, corta cualquier
# modelo que no acabe en :free y no sea intfloat/multilingual-e5-large, y
# guarda cada petición y su respuesta, sin la cabecera Authorization, en
# salidas/registro.jsonl. Antes de la primera petición y al final lee el
# uso de la clave en /api/v1/key, y sale con error si ha subido más de
# TOPE dólares (por defecto 1, el límite que tiene además la propia clave
# de los libros).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real; las ejecuciones de ./mvnw spring-boot:run y las
# de ./mvnw verify, además, en NN-nombre-recortada.txt, sin las líneas de
# Maven (la cabecera de cada recorte dice qué quita). Cada petición a
# POST /asistente/peticiones lleva en la cabecera lo que vio registro.py:
# cada petición al modelo de chat (una por vuelta) con sus mensajes, las
# herramientas del cuerpo, las llamadas que pidió el modelo y los
# resultados que volvieron; y, aparte, NN-nombre-ejecutadas.txt, las
# líneas que escribió HerramientasCatalogo mientras tanto, con el hilo.
# Lo que guarda RegistroSalidasAdvisor (una carpeta salidas/AAAA-MM-DD/
# dentro de catalogo, también en las pruebas) se copia al terminar a
# salidas/registro-salidas/; las vueltas de una petición, además, en
# NN-nombre.txt. El informe de Cap12PeticionesTest
# (target/medida-peticiones.txt), en NN-informe-nombre.txt. Las rutas de
# OBRA se cambian por «…», la carpeta personal por «~» (también en las
# cabeceras) y el usuario de la máquina por «…». Lo que escribe en la
# terminal queda en salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap12}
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
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/cap12/catalogo
PAQUETE=src/main/java/com/ejemplo/catalogo
ASISTENTE=$PAQUETE/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo
DES=compose-desarrollo.yaml
INFORME=target/medida-peticiones.txt
PETICIONES=$REPO/ejemplos/documentos/peticiones.json
TECLADO="¿Cuánto cuesta el teclado?"
CINCUENTA="¿Qué puedo comprar con 50 euros?"
COMPARA="Compara el precio del teclado con el del monitor."
INEXISTENTE="¿Cuánto cuesta el producto 42?"
WEBCAM="Da de alta la webcam de este correo:"

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap12|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap12/catalogo frente a ejemplos/cap12/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap12/catalogo" 2>/dev/null; then
    echo "ejemplos/cap12/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap12/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap12/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap12/catalogo de $REF> …/cap12/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap12/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap12/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap12/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap12/catalogo de $REF: hay diferencias" \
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
for ruta in ejemplos/cap11/catalogo/pom.xml ejemplos/documentos/correos/01-webcam.txt; do
  if ! git -C "$REPO" cat-file -e "$REF:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
[[ -f "$PETICIONES" ]] || { echo "No encuentro $PETICIONES." >&2; exit 1; }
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
mkdir -p "$OBRA/cap12"
n=0

# La lista de modelos del día, para las cabeceras: no necesita clave.
curl -s "$URL/models" -o "$tmp/lista.json"
hoy=$(jq -r --arg m "$MODELO" \
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista.json" | sed -n 1p)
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

segundos() {  # segundos <s con punto>: con un decimal y coma
  awk -v x="$1" 'BEGIN { printf "%.1f", x }' | tr . ,
}

# chat <desde>: cuántas peticiones POST a /chat/completions vio registro.py
# desde la línea <desde> de registro.jsonl.
chat() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -s '[.[] | select(.metodo == "POST" and (.ruta | endswith("/chat/completions")))] | length'
}

# visto <desde>: lo que vio registro.py desde la línea <desde> de
# registro.jsonl: de cada petición a /chat/completions, el modelo, las
# opciones, las herramientas del cuerpo por su nombre y cada mensaje con
# sus caracteres y su primera línea (los de una llamada a una herramienta,
# con la herramienta y sus argumentos; los resultados, enteros si caben en
# 160 caracteres), y de la respuesta, finish_reason, los tokens, el coste,
# el contenido y las llamadas que pide. De un GET, solo la ruta: el cuerpo
# no se guarda. Los saltos de línea de un texto se ven como \n.
visto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -r --slurpfile l "$tmp/lista.json" '
    def corto($n): if length > $n then .[0:$n] + "…» (\(length) caracteres)" else . + "»" end;
    "Petición que vio registro.py: \(.metodo) \(.ruta), HTTP \(.codigo), en \((.ms / 100 | round) / 10 | tostring | sub("\\."; ",")) s",
    (if .peticion then
      .peticion.model as $m |
      "  Modelo pedido: \($m)",
      "  Identificador fechado: \(([$l[0].data[] | select(.id == $m) | .canonical_slug] | first) // "no está en /api/v1/models")",
      "  Opciones del cuerpo: \([.peticion | to_entries[] | select(.key | IN("max_tokens", "max_completion_tokens", "temperature", "seed", "parallel_tool_calls", "tool_choice")) | "\(.key) \(.value)"] | if length == 0 then "ninguna" else join(", ") end)",
      "  Herramientas del cuerpo (tools): \(if .peticion.tools then [.peticion.tools[].function.name] | "\(length): \(join(", "))" else "ninguna" end)",
      "  Mensajes del cuerpo: \(.peticion.messages | length)",
      (.peticion.messages[] | (.content // "" | if type == "string" then . else tostring end) as $c |
        if .role == "tool" then
          "    tool, \($c | length) caracteres, resultado de \(.tool_call_id): «\($c | gsub("\n"; "\\n") | corto(160))"
        else
          "    \(.role), \($c | length) caracteres: «\($c | split("\n")[0] // "" | if length > 90 then .[0:90] + "…" else . end)»",
          (.tool_calls // [] | .[] | "      llamada \(.id): \(.function.name) \(.function.arguments)")
        end)
     else empty end),
    ((.respuesta | fromjson?) as $r |
      if $r.choices then
        "  Respuesta: modelo \($r.model), origen \($r.provider // "-"); finish_reason: \($r.choices[0].finish_reason); tokens: \($r.usage.prompt_tokens) de entrada, \($r.usage.completion_tokens) de salida (\($r.usage.completion_tokens_details.reasoning_tokens // 0) de razonamiento); coste: \($r.usage.cost)",
        "  Contenido de la respuesta: \($r.choices[0].message.content // "null" | gsub("\n"; "\\n"))",
        (($r.choices[0].message.tool_calls // []) as $t |
          "  Llamadas pedidas en la respuesta: \($t | length)",
          ($t[] | "    \(.id): \(.function.name) \(.function.arguments)"))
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
  if [[ "${PASO_MODELO:-}" == resumen ]]; then
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - $3 + 1)), por modelo pedido:"
    gasto "$3" | sed 's/^/  /'
  elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/cap12/catalogo
# y guarda su salida (también la de error) con la cabecera y el código.
# PASO_MODELO, si está, va a la cabecera; si es «resumen», la cabecera
# lleva las peticiones que vio registro.py durante el paso, por modelo.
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
# Maven, en OBRA/cap12/catalogo, con su cabecera y su código de salida.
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

# medir <nombre> <qué>: ./mvnw verify -Dgroups=modelo -Dtest=Cap12PeticionesTest
# con el modelo por registro.py, su recorte y el informe de la medida.
medir() {
  local completo
  rm -f "$PROYECTO/$INFORME"
  PASO_TIEMPO=si PASO_MODELO=resumen \
    paso "$1" "./mvnw verify -Dgroups=modelo -Dtest=Cap12PeticionesTest (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS; PROVEEDOR_URL=$via, registro.py, que reenvía a $URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $2)" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify -Dgroups=modelo -Dtest=Cap12PeticionesTest
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso)"
    echo "y el resultado de Maven, cortadas a 240 caracteres."
    echo; corte "$completo"; } > "$fichero"
  guardado
  siguiente "informe-$1"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: $INFORME, el que escribe Cap12PeticionesTest al acabar"
    echo "en $(basename "$completo")"
    echo
    if [[ -f "$PROYECTO/$INFORME" ]]; then cat "$PROYECTO/$INFORME"
    else echo "No está: la medida no llegó al final."; fi; } > "$fichero"
  guardado
}

# gasto <desde>: por modelo pedido, las peticiones POST que vio registro.py
# desde la línea <desde>, con sus códigos HTTP, los tokens de entrada y de
# salida y la suma de usage.cost.
gasto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" | python3 -c '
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
for modelo, (n, entrada, salida, coste, codigos) in modelos.items():
    http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(codigos.items()))
    peticiones = "petición" if n == 1 else "peticiones"
    dolares = f"{coste:.10f}".rstrip("0").rstrip(".")
    print(f"{modelo}: {n} {peticiones} ({http}); "
          f"tokens: {entrada} de entrada, {salida} de salida; usage.cost sumado: {dolares}")
'
}

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}

# peticion <nombre> <texto> [fichero]: POST de la petición a
# /asistente/peticiones, con el cuerpo <texto> o, si se da, el del fichero
# (y la orden con la que se construye, en PETICION_ORDEN), con el código
# HTTP, el tiempo, lo que vio registro.py y la respuesta (el JSON, con jq
# si lo es). Después, en NN-nombre-ejecutadas.txt, las líneas de
# HerramientasCatalogo que escribió catalogo mientras tanto.
peticion() {
  local nombre=$1 texto=$2 cuerpo=${3:-} antes medida http seg orden desde
  local ruta=/asistente/peticiones
  if [[ -n "$cuerpo" ]]; then
    orden="$PETICION_ORDEN | curl -s localhost:$PUERTO$ruta -H 'Content-Type: text/plain' --data-binary @-"
  else
    orden="curl -s localhost:$PUERTO$ruta -H 'Content-Type: text/plain' -d '$texto'"
    cuerpo="$tmp/cuerpo"
    printf '%s' "$texto" > "$cuerpo"
  fi
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  desde=$(($(wc -l < "$log") + 1))
  rm -f "$tmp/respuesta"
  medida=$(curl -s "localhost:$PUERTO$ruta" --max-time 1800 \
    -H 'Content-Type: text/plain' --data-binary @"$cuerpo" \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(segundos "${medida#* }")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "catalogo: OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS; PROVEEDOR_URL=$via (registro.py, que reenvía a $URL)"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1)); al modelo de chat (POST /chat/completions), una por vuelta: $(chat "$antes")"
    visto "$antes"
    echo
    if [[ -f "$tmp/respuesta" ]]; then
      jq . "$tmp/respuesta" 2>/dev/null || { cat "$tmp/respuesta"; echo; }
    fi
  } | recorta > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (cat "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
  siguiente "$nombre-ejecutadas"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Del registro de catalogo durante $(basename "$(anterior 1)"), las líneas de"
    echo "HerramientasCatalogo (grep HerramientasCatalogo), con el hilo entre"
    echo "corchetes y sin la fecha, el proceso ni el nombre de la clase."
    echo
    tail -n +"$desde" "$log" | grep HerramientasCatalogo | recorta |
      sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+[+-][0-9:]+ +([A-Z]+) [0-9]+ --- \[catalogo\] (\[[^]]*\]) [^:]+: /\1 \2 /' || true
  } > "$fichero"
  guardado
}

# vueltas <nombre> <antes>: los ficheros que escribió RegistroSalidasAdvisor
# con la etiqueta peticion después de los <antes> que ya había (los de la
# última petición, uno por vuelta), cada uno con sus mensajes enteros.
vueltas() {
  local relativo
  siguiente "$1"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Los ficheros de RegistroSalidasAdvisor de $(basename "$(anterior 2)") (etiqueta"
    echo "peticion; enteros, en salidas/registro-salidas/), uno por llamada al modelo,"
    echo "con: jq -r '\"modelo: \\(.modeloServido) (\\(.identificadorFechado)); tokens: \\(.tokensEntrada) de entrada, \\(.tokensSalida) de salida; motivo de parada: \\(.motivoParada)\", (.mensajes[] | \"--- \\(.tipo), \\(.texto // \"\" | length) caracteres\", .texto), \"--- respuesta\", .respuesta' <fichero>"
    (cd "$PROYECTO" && ls salidas/*/*-peticion-*.json | sort | tail -n +"$(($2 + 1))") |
      while read -r relativo; do
        echo
        echo "=== $relativo"
        jq -r '"modelo: \(.modeloServido) (\(.identificadorFechado)); tokens: \(.tokensEntrada) de entrada, \(.tokensSalida) de salida; motivo de parada: \(.motivoParada)",
          (.mensajes[] | "--- \(.tipo), \(.texto // "" | length) caracteres", .texto),
          "--- respuesta", .respuesta' "$PROYECTO/$relativo"
      done
  } > "$fichero"
  guardado
}

registradas() {  # cuántos ficheros con la etiqueta peticion hay ya
  (cd "$PROYECTO" && ls salidas/*/*-peticion-*.json 2>/dev/null | wc -l | tr -d ' ')
}

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 12 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap11/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i antes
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

  echo "El catalogo del capítulo 11"
  git -C "$REPO" archive "$REF" ejemplos/cap11/catalogo ejemplos/documentos/correos |
    tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap11/catalogo" "$OBRA/cap12/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/correos" "$OBRA/documentos/"
  cp "$PETICIONES" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap11/catalogo ejemplos/documentos/correos,"
    echo "copiados a cap12/catalogo/ y documentos/; y ejemplos/documentos/peticiones.json"
    echo "del árbol de trabajo, a documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "peticiones.json: sha256 $(shasum -a 256 "$PETICIONES" | cut -d' ' -f1)"
    echo "Copiado (find cap12/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap12/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  # El PostgreSQL de desarrollo, levantado aparte: Spring Boot no lo para al
  # terminar cada ejecución.
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  echo

  echo "Una herramienta es un método"
  cp "$PASOS/ProductoRepository.java" "$PROYECTO/$PAQUETE/"
  cp "$PASOS/HerramientasCatalogo.java" "$PASOS/LlamadasAdvisor.java" \
    "$PASOS/RespuestaPeticion.java" "$PASOS/PeticionesService.java" \
    "$PASOS/PeticionesController.java" "$PROYECTO/$ASISTENTE/"
  antes=$(($(lineas_registro) + 1))
  arranque servidor "HerramientasCatalogo con las cuatro herramientas y POST /asistente/peticiones" ""
  peticion teclado "$TECLADO"
  siguiente esquema
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "De salidas/registro.jsonl, la primera petición a /chat/completions de"
    echo "$(basename "$(anterior 2)"): el campo tools del cuerpo, que Spring AI genera"
    echo "con HerramientasCatalogo, tal cual (jq '.peticion.tools')."
    echo
    tail -n +"$antes" "$SALIDAS/registro.jsonl" |
      jq -s 'map(select(.metodo == "POST")) | first | .peticion.tools'
  } > "$fichero"
  guardado
  parar
  cp "$PASOS/HerramientasCatalogo-directa.java" "$PROYECTO/$ASISTENTE/HerramientasCatalogo.java"
  arranque servidor-directa "buscarPorNombre con returnDirect = true" ""
  peticion directa "$TECLADO"
  parar
  cp "$PASOS/HerramientasCatalogo.java" "$PROYECTO/$ASISTENTE/"
  echo

  echo "Ver el intercambio"
  arranque servidor-intercambio "RegistroSalidasAdvisor del capítulo 5" ""
  antes=$(registradas)
  peticion cincuenta "$CINCUENTA"
  vueltas cincuenta-vueltas "$antes"
  parar
  cp "$PASOS/RegistroSalidasAdvisor.java" "$PROYECTO/$ASISTENTE/"
  arranque servidor-registro "RegistroSalidasAdvisor con las llamadas y los resultados" ""
  antes=$(registradas)
  peticion cincuenta-registro "$CINCUENTA"
  vueltas cincuenta-registro-vueltas "$antes"
  antes=$(registradas)
  peticion compara "$COMPARA"
  vueltas compara-vueltas "$antes"
  parar
  arranque servidor-una-llamada "spring.ai.openai.chat.parallel-tool-calls=false" \
    "--spring.ai.openai.chat.parallel-tool-calls=false"
  peticion compara-una-llamada "$COMPARA"
  parar
  echo

  echo "Cuando la herramienta falla"
  arranque servidor-fallo "spring.ai.tools.throw-exception-on-error sin fijar (false)" ""
  peticion inexistente "$INEXISTENTE"
  parar
  arranque servidor-propagar "spring.ai.tools.throw-exception-on-error=true" \
    "--spring.ai.tools.throw-exception-on-error=true"
  peticion propagado "$INEXISTENTE"
  parar
  consulta modelos-herramientas "curl -s $URL/models | jq -r '.data[] | select(.id | endswith(\":free\")) | \"\\(.id) \\(.supported_parameters | index(\"tools\") != null)\"'" \
    sh -c "curl -s '$URL/models' | jq -r '.data[] | select(.id | endswith(\":free\")) | \"\\(.id) \\(.supported_parameters | index(\"tools\") != null)\"'"
  echo

  echo "La descripción es el contrato"
  cp "$PASOS/Cap12PeticionesTest.java" "$PROYECTO/$PRUEBAS/asistente/"
  cp "$PASOS/HerramientasCatalogo-ambigua.java" "$PROYECTO/$ASISTENTE/HerramientasCatalogo.java"
  medir medida-ambigua "buscarPorNombre y buscarProductos con la descripción «Busca productos.» y sin @ToolParam"
  cp "$PASOS/HerramientasCatalogo.java" "$PROYECTO/$ASISTENTE/"
  medir medida "las descripciones de HerramientasCatalogo"
  arranque servidor-webcam "el estado final" ""
  PETICION_ORDEN="{ echo '$WEBCAM'; echo; cat ../../documentos/correos/01-webcam.txt; }"
  { echo "$WEBCAM"; echo; cat "$OBRA/documentos/correos/01-webcam.txt"; } > "$tmp/webcam"
  peticion webcam "$WEBCAM" "$tmp/webcam"
  consulta productos "curl -s localhost:$PUERTO/productos | jq" \
    sh -c "curl -s localhost:$PUERTO/productos | jq"
  parar
  echo

  echo "El estado final"
  cp "$PASOS/ModeloFalso.java" "$PASOS/Cap12Test.java" "$PROYECTO/$PRUEBAS/asistente/"
  verificar verify "con Cap12Test"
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
    echo "todo el guion, los tokens y la suma de usage.cost de cada respuesta, en"
    echo "dólares; y la diferencia de usage en $URL/key."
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
