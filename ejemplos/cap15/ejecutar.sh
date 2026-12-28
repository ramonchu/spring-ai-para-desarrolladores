#!/usr/bin/env bash
# ejemplos/cap15/ejecutar.sh — los pasos del capítulo 15 en el orden del
# texto: catalogo como servidor MCP (el starter
# spring-ai-starter-mcp-server-webmvc sin nada más, que no publica las @Tool
# del 12; @McpTool y @McpToolParam en HerramientasCatalogo y los cinco
# manuales con @McpResource en ManualesCatalogo, sin
# spring.ai.mcp.server.protocol, con el transporte SSE); transporte y
# revisión (spring.ai.mcp.server.protocol=MODERN, la revisión 2026-07-28, y
# lo que publica catalogo, preguntado con curl en JSON-RPC: server/discover,
# tools/list, resources/templates/list y resources/read); un cliente MCP en
# Spring (asistente-mcp, con spring-ai-starter-mcp-client y la conexión en
# spring.ai.mcp.client.streamable-http.connections con el protocolo MODERN:
# «¿Qué productos cuestan menos de 50 euros?», con el registro del cliente y
# el del servidor; los errores provocados: el cliente MODERN contra catalogo
# en STREAMABLE, el servidor parado al arrancar el cliente y lo que pasa
# cuando vuelve, una herramienta renombrada en el servidor que el cliente
# sigue pidiendo y dos herramientas con el mismo nombre, una local y otra
# remota; Cap15Test y ./mvnw verify de los dos proyectos); qué se expone y
# qué no (un alta marcada con requiresConfirmation publicada por MCP y
# llamada con curl; dónde escucha catalogo, con server.address=127.0.0.1,
# y la misma llamada con la cabecera Origin de un navegador; el cambio de una línea de prompts/extraer-ficha.st que
# deja la ficha sin garantiaMeses, con ./mvnw verify en verde); lo que ha
# costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, Docker con Compose (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY. El modelo de
# chat, nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el
# límite diario de peticiones (unas 15 en este guion, una por vuelta del
# bucle de herramientas; salidas/NN-coste.txt da las que fueron) y en el de
# 20 por minuto. El de embeddings no se usa: ni catalogo ni asistente-mcp
# lo llaman en este guion. La clave no se escribe en ningún fichero: al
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
# compose-desarrollo.yaml), porque los borra con docker compose down -v al
# terminar. La base empieza vacía (un volumen nuevo) y Flyway la deja con
# los cinco productos de V2 a V4 y alta_pendiente sin filas. Los
# contenedores de Testcontainers los borra Ryuk.
# ~/.testcontainers.properties de esta máquina apaga Ryuk; el guion lo
# enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector, y
# con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# Los proyectos se rehacen en OBRA (por defecto .prueba/cap15 del
# repositorio, que se borra y se crea de nuevo) desde ejemplos/cap14/catalogo
# del commit REF (por defecto HEAD), sacado con git archive: el estado en
# que lo deja el capítulo 14, no el árbol de trabajo. Va a
# OBRA/cap15/catalogo, y los manuales y los correos de ejemplos/documentos
# del mismo commit, a OBRA/documentos (../../documentos desde catalogo).
# asistente-mcp se crea en OBRA/cap15/asistente-mcp con los ficheros de
# pasos/asistente-mcp, el mvnw, mvnw.cmd, .mvn/ y .gitattributes de
# catalogo, y su copia de RegistroSalidasAdvisor, ListaModelos y
# RegistroSalidasConfig, sacada de catalogo con el paquete cambiado. Sobre
# esas copias aplica los pasos con las órdenes del texto (./mvnw
# spring-boot:run, docker compose, curl, ./mvnw verify) y con los ficheros
# de pasos/, en este orden: catalogo/pom.xml; catalogo/HerramientasCatalogo.java
# y catalogo/ManualesCatalogo.java; catalogo/application.properties; los
# de asistente-mcp; catalogo/HerramientasCatalogo-renombrada.java, y otra
# vez el final; asistente-mcp/HerramientasLocales.java con
# asistente-mcp/PreguntasController-con-locales.java,
# asistente-mcp/NombresSinPrefijo.java, y otra vez el
# PreguntasController.java final, sin los otros dos; catalogo/Cap15Test.java;
# catalogo/HerramientasAltaDirecta.java con catalogo/AltaPorMcp.java, que
# se quitan después; catalogo/prompts/extraer-ficha-sin-garantia.st, y otra
# vez el extraer-ficha.st del 14. Los ficheros sin sufijo son los finales;
# cada «-sufijo» va con su nombre sin él. Las propiedades de los errores
# que no cambian ningún fichero (spring.ai.mcp.server.protocol=STREAMABLE,
# la lista guardada cinco minutos) van como argumentos de ./mvnw
# spring-boot:run. No lee ni escribe ejemplos/cap15/catalogo ni
# ejemplos/cap15/asistente-mcp. Al final compara OBRA/cap15/catalogo y
# OBRA/cap15/asistente-mcp con los de ejemplos/cap15 del commit REF,
# sacados con git archive, y lo guarda en salidas/final-diff.txt; con el
# argumento comparar, solo hace esa comparación sobre el OBRA de una
# ejecución anterior, y añade el resultado al final de salidas/terminal.txt.
# Maven no rehace ningún bloqueo de dependencias: los dos starters de MCP
# están en pom.xml y en ~/.m2.
#
# catalogo arranca como servidor web en el puerto PUERTO (por defecto 8080,
# por SERVER_PORT) y asistente-mcp en PUERTO_ASISTENTE (por defecto 8081,
# por SERVER_PORT, con CATALOGO_URL=http://localhost:PUERTO); el guion se
# para si alguno está ocupado. Las llamadas al proveedor pasan por
# registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y no sea intfloat/multilingual-e5-large, y guarda cada petición y su
# respuesta, sin la cabecera Authorization, en salidas/registro.jsonl, con
# el momento en que llegó. Antes de la primera petición y al final lee el
# uso de la clave en /api/v1/key, y sale con error si ha subido más de TOPE
# dólares (por defecto 1, el límite que tiene además la propia clave del
# libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real; los arranques con ./mvnw spring-boot:run y las
# ejecuciones de ./mvnw verify, además, en NN-nombre-recortada.txt, sin las
# líneas de Maven (la cabecera de cada recorte dice qué quita). Cada
# pregunta a POST /preguntas lleva en la cabecera lo que vio registro.py
# (cada petición al modelo con sus mensajes, las herramientas del cuerpo,
# las llamadas que pidió el modelo y los resultados que volvieron) y,
# aparte, NN-nombre-cliente.txt y NN-nombre-servidor.txt: lo que
# escribieron en su registro asistente-mcp y catalogo mientras tanto, sin
# la fecha, el proceso ni el hilo. Lo que guarda RegistroSalidasAdvisor
# (una carpeta salidas/AAAA-MM-DD/ dentro de cada proyecto, también en las
# pruebas) se copia al terminar a salidas/registro-salidas/catalogo y
# salidas/registro-salidas/asistente-mcp. Las rutas de OBRA se cambian por
# «…», la carpeta personal por «~» (también en las cabeceras) y el usuario
# de la máquina por «…». Lo que escribe en la terminal queda en
# salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap15}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
PUERTO_ASISTENTE=${PUERTO_ASISTENTE:-8081}
# Si no son el 8080 y el 8081, la cabecera de cada arranque lo dice: el
# registro de Tomcat da ese puerto.
puerto_web=""
[[ "$PUERTO" == 8080 ]] || puerto_web="SERVER_PORT=$PUERTO"
puerto_asistente=""
[[ "$PUERTO_ASISTENTE" == 8081 ]] || puerto_asistente="SERVER_PORT=$PUERTO_ASISTENTE"
TOPE=${TOPE:-1}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
EMBEDDINGS=intfloat/multilingual-e5-large
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/cap15/catalogo
ASISTENTE=$OBRA/cap15/asistente-mcp
PAQUETE=src/main/java/com/ejemplo/catalogo/asistente
PAQUETE_MCP=src/main/java/com/ejemplo/asistentemcp
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
DES=compose-desarrollo.yaml
CORREO=../../documentos/correos/01-webcam.txt
REVISION=2026-07-28
# La pregunta del capítulo, escrita para el libro.
PREGUNTA="¿Qué productos cuestan menos de 50 euros?"
LISTA_GUARDADA="--spring.ai.mcp.server.modern.list-ttl=5m --spring.ai.mcp.server.modern.list-cache-scope=public"
recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap15|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: los dos proyectos de OBRA/cap15 frente a los de ejemplos/cap15
# del commit REF.
comparar() {
  local tmp proyecto arbol iguales=si
  for proyecto in catalogo asistente-mcp; do
    if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap15/$proyecto" 2>/dev/null; then
      echo "ejemplos/cap15/$proyecto no está en $REF: haz commit y lanza" >&2
      echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
      return 1
    fi
    [[ -d "$OBRA/cap15/$proyecto" ]] ||
      { echo "No hay $OBRA/cap15/$proyecto: lanza antes ./ejecutar.sh." >&2; return 1; }
  done
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap15/catalogo ejemplos/cap15/asistente-mcp |
    tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    for proyecto in catalogo asistente-mcp; do
      arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap15/$proyecto")
      echo
      echo "Orden: diff -r --exclude=target --exclude=salidas <ejemplos/cap15/$proyecto de $REF> …/cap15/$proyecto"
      echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap15/$proyecto)"
      if diff -r --exclude=target --exclude=salidas "$tmp/ejemplos/cap15/$proyecto" \
          "$OBRA/cap15/$proyecto" > "$tmp/diff"; then
        echo "Sin diferencias."
      else
        iguales=no
        recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
      fi
    done
  } > "$SALIDAS/final-diff.txt"
  rm -rf "${tmp:?}"
  if [[ "$iguales" == si ]]; then
    echo "Comparación con ejemplos/cap15/catalogo y ejemplos/cap15/asistente-mcp de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap15 de $REF: hay diferencias (salidas/final-diff.txt)."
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
for ruta in ejemplos/cap14/catalogo/pom.xml ejemplos/documentos/correos/01-webcam.txt \
    ejemplos/documentos/manuales/3-raton.md; do
  if ! git -C "$REPO" cat-file -e "$REF:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
for puerto in "$PUERTO" "$PUERTO_ASISTENTE"; do
  if lsof -nP -iTCP:"$puerto" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "El puerto $puerto está ocupado: lanza el guion con PUERTO=<otro libre>" >&2
    echo "y PUERTO_ASISTENTE=<otro libre>." >&2
    exit 1
  fi
done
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
app_catalogo=""
app_asistente=""
log_catalogo=""
log_asistente=""
registro=""
arranques=0
parar_procesos() {  # catalogo, asistente-mcp y registro.py, si siguen vivos
  local p
  for p in "$app_catalogo" "$app_asistente" "$registro"; do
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
mkdir -p "$SALIDAS"
rm -f "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl
rm -rf "${SALIDAS:?}/registro-salidas"
rm -rf "${OBRA:?}"
mkdir -p "$OBRA/cap15"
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
      "  Mensajes del cuerpo: \(.peticion.messages // [] | length)",
      ((.peticion.messages // [])[] | (.content // "" | if type == "string" then . else tostring end) as $c |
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
  if [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <carpeta> <nombre> <orden en texto> <orden…>: la ejecuta en
# <carpeta> y guarda su salida (también la de error) con la cabecera y el
# código. PASO_MODELO, si está, va a la cabecera.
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
  segundos=$(($(date +%s) - inicio))
  {
    cabecera "$orden" "Código de salida: $codigo" "$antes" "${PASO_TIEMPO:+$segundos}"
    echo
    tr -d '\r' < "$tmp/salida"  # las cabeceras de HTTP de curl -i acaban en CRLF
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# consulta <nombre> <orden del texto> <orden…>: una orden que no pasa por
# Maven, en OBRA/cap15/catalogo, con su cabecera y su código de salida.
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

# arrancar <catalogo|asistente> <nombre> <qué se ve> <argumentos o "">:
# ./mvnw spring-boot:run en segundo plano, como servidor web, hasta que
# arranca (y lo deja arrancado: arrancada=si) o termina con error
# (arrancada=no). Guarda el registro de Spring Boot hasta ese momento y su
# recorte.
arrancar() {
  local quien=$1 nombre=$2 que=$3 argumentos=$4 i orden codigo="" carpeta marca entorno log pid
  local maven=(./mvnw spring-boot:run)
  orden="./mvnw spring-boot:run"
  if [[ -n "$argumentos" ]]; then
    maven+=("-Dspring-boot.run.arguments=$argumentos")
    orden="$orden \"-Dspring-boot.run.arguments=$argumentos\""
  fi
  arranques=$((arranques + 1))
  log="$tmp/$quien-$arranques.log"
  set -m
  if [[ "$quien" == catalogo ]]; then
    carpeta=$PROYECTO
    marca='Started CatalogoApplication'
    entorno="OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS, PROVEEDOR_URL=$via (registro.py)${puerto_web:+, $puerto_web}"
    (cd "$carpeta" && exec env "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
      "PROVEEDOR_URL=$via" SERVER_PORT="$PUERTO" "${maven[@]}") > "$log" 2>&1 &
    pid=$!
    app_catalogo=$pid
    log_catalogo=$log
  else
    carpeta=$ASISTENTE
    marca='Started AsistenteMcpApplication'
    entorno="OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, PROVEEDOR_URL=$via (registro.py), CATALOGO_URL=http://localhost:$PUERTO${puerto_asistente:+, $puerto_asistente}"
    (cd "$carpeta" && exec env "MODELO_CHAT=$MODELO" "PROVEEDOR_URL=$via" \
      "CATALOGO_URL=http://localhost:$PUERTO" SERVER_PORT="$PUERTO_ASISTENTE" "${maven[@]}") > "$log" 2>&1 &
    pid=$!
    app_asistente=$pid
    log_asistente=$log
  fi
  set +m
  siguiente "$nombre"
  arrancada=no
  for i in $(seq 600); do
    if grep -q "$marca" "$log"; then arrancada=si; break; fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
  done
  if [[ "$arrancada" == no ]]; then
    set +e
    wait "$pid" 2>/dev/null
    codigo=$?
    set -e
    if [[ "$quien" == catalogo ]]; then app_catalogo=""; else app_asistente=""; fi
  fi
  {
    cabecera "cd ${carpeta#"$OBRA/cap15/"} && $orden ($entorno; $que)" \
      "$([[ "$arrancada" == si ]] && echo "Resultado: arrancó (${marca}); el registro, hasta ese momento" || echo "Resultado: terminó sin arrancar, código de salida $codigo")" 0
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
      grep -v -E '^\[(INFO|WARNING)\]|^\[ERROR\] [^B]|^\[ERROR\] *$' | sin_fecha; } > "$fichero"
  guardado
  [[ "$arrancada" == si ]]
}

# parar <catalogo|asistente>: detiene la aplicación (Maven y Java) y espera
# a que acabe y deje libre su puerto.
parar() {
  local quien=$1 pid puerto i
  if [[ "$quien" == catalogo ]]; then pid=$app_catalogo; puerto=$PUERTO; app_catalogo=""
  else pid=$app_asistente; puerto=$PUERTO_ASISTENTE; app_asistente=""; fi
  [[ -n "$pid" ]] || return 0
  kill -TERM -- -"$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  for i in $(seq 60); do
    kill -0 -- -"$pid" 2>/dev/null || break
    sleep 1
  done
  for i in $(seq 30); do
    lsof -nP -iTCP:"$puerto" -sTCP:LISTEN >/dev/null 2>&1 || return 0
    sleep 1
  done
}

# pregunta <nombre> <texto>: POST /preguntas a asistente-mcp, con el código
# HTTP, el tiempo, lo que vio registro.py y la respuesta (el JSON, con jq si
# lo es). Después, NN-nombre-cliente.txt y NN-nombre-servidor.txt, lo que
# escribieron asistente-mcp y catalogo en su registro mientras tanto.
# PREGUNTA_NOTA, si está, va a la cabecera.
pregunta() {
  local nombre=$1 texto=$2 antes medida http seg desde_a=1 desde_c=1 respondida
  [[ -n "$log_asistente" ]] && desde_a=$(($(wc -l < "$log_asistente") + 1))
  [[ -n "$app_catalogo" ]] && desde_c=$(($(wc -l < "$log_catalogo") + 1))
  siguiente "$nombre"
  respondida=$fichero
  antes=$(($(lineas_registro) + 1))
  printf '%s' "$texto" > "$tmp/cuerpo"
  rm -f "$tmp/respuesta"
  medida=$(curl -s "localhost:$PUERTO_ASISTENTE/preguntas" --max-time 600 \
    -H 'Content-Type: text/plain' --data-binary @"$tmp/cuerpo" \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(segundos "${medida#* }")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s localhost:$PUERTO_ASISTENTE/preguntas -H 'Content-Type: text/plain' -d '$texto' | jq"
    echo "asistente-mcp: OPENROUTER_API_KEY, MODELO_CHAT=$MODELO; PROVEEDOR_URL=$via (registro.py, que reenvía a $URL); CATALOGO_URL=http://localhost:$PUERTO"
    echo "catalogo: $([[ -n "$app_catalogo" ]] && echo "arrancado en el puerto $PUERTO" || echo parado)"
    if [[ -n "${PREGUNTA_NOTA:-}" ]]; then echo "$PREGUNTA_NOTA"; fi
    echo "Respuesta de asistente-mcp: HTTP $http, en $seg s"
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1)); al modelo de chat (POST /chat/completions), una por vuelta: $(chat "$antes")"
    visto "$antes"
    echo
    if [[ -f "$tmp/respuesta" ]]; then
      jq . "$tmp/respuesta" 2>/dev/null || { cat "$tmp/respuesta"; echo; }
    fi
  } | recorta > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (jq -r '.texto // .error // empty' "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
  siguiente "$nombre-cliente"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Del registro de asistente-mcp durante $(basename "$respondida"): todas"
    echo "sus líneas, sin la fecha, el proceso ni el hilo, sin las de la pila de"
    echo "llamadas que empiezan por «at », cortadas a 240 caracteres."
    echo
    tail -n +"$desde_a" "$log_asistente" | recorta | sin_fecha
  } > "$fichero"
  guardado
  siguiente "$nombre-servidor"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    if [[ -n "$app_catalogo" ]]; then
      echo "Del registro de catalogo durante $(basename "$respondida"): todas sus"
      echo "líneas, sin la fecha, el proceso ni el hilo, sin las de la pila de"
      echo "llamadas que empiezan por «at », cortadas a 240 caracteres."
      echo
      tail -n +"$desde_c" "$log_catalogo" | recorta | sin_fecha
    else
      echo "catalogo estaba parado durante $(basename "$respondida"): no hay registro."
    fi
  } > "$fichero"
  guardado
}

# jsonrpc <nombre> <método> <params sin _meta> [Mcp-Name]: un mensaje de
# JSON-RPC a /mcp de catalogo con curl, con las cabeceras y el _meta de la
# revisión 2026-07-28, y la respuesta con jq. ORIGEN, si está, va en la
# cabecera Origin, la que pone el navegador.
jsonrpc() {
  local nombre=$1 metodo=$2 params=$3 nombre_mcp=${4:-} cuerpo meta http
  local cabeceras=(-H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream'
    -H "Mcp-Method: $metodo" -H "MCP-Protocol-Version: $REVISION")
  local orden="curl -s localhost:$PUERTO/mcp -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' -H 'Mcp-Method: $metodo' -H 'MCP-Protocol-Version: $REVISION'"
  if [[ -n "$nombre_mcp" ]]; then
    cabeceras+=(-H "Mcp-Name: $nombre_mcp")
    orden="$orden -H 'Mcp-Name: $nombre_mcp'"
  fi
  if [[ -n "${ORIGEN:-}" ]]; then
    cabeceras+=(-H "Origin: $ORIGEN")
    orden="$orden -H 'Origin: $ORIGEN'"
  fi
  meta="\"_meta\": {\"io.modelcontextprotocol/protocolVersion\": \"$REVISION\", \"io.modelcontextprotocol/clientCapabilities\": {}, \"io.modelcontextprotocol/clientInfo\": {\"name\": \"curl\", \"version\": \"8\"}}"
  if [[ "$params" == "{}" ]]; then params="{$meta}"; else params="${params%\}}, $meta}"; fi
  cuerpo="{\"jsonrpc\": \"2.0\", \"id\": 1, \"method\": \"$metodo\", \"params\": $params}"
  siguiente "$nombre"
  rm -f "$tmp/rpc"
  http=$(curl -s "localhost:$PUERTO/mcp" "${cabeceras[@]}" -d "$cuerpo" -o "$tmp/rpc" -w '%{http_code}') || true
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden -d '$cuerpo' | jq"
    echo "Respuesta de catalogo: HTTP $http"
    echo
    jq . "$tmp/rpc" 2>/dev/null || { cat "$tmp/rpc" 2>/dev/null; echo; }
  } | recorta > "$fichero"
  printf '%-34s %s\n' "$(basename "$fichero" .txt)" "$http"
}

# ficha <nombre>: POST /asistente/fichas de catalogo con el correo 01.
ficha() {
  local antes http
  siguiente "$1"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/ficha"
  http=$(cd "$PROYECTO" && curl -s "localhost:$PUERTO/asistente/fichas" -H 'Content-Type: text/plain' \
    --data-binary @"$CORREO" -o "$tmp/ficha" -w '%{http_code}') || true
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s localhost:$PUERTO/asistente/fichas -H 'Content-Type: text/plain' --data-binary @$CORREO | jq"
    echo "catalogo: OPENROUTER_API_KEY, MODELO_CHAT=$MODELO; PROVEEDOR_URL=$via (registro.py, que reenvía a $URL)"
    echo "Respuesta de catalogo: HTTP $http"
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1)); al modelo de chat: $(chat "$antes")"
    visto "$antes"
    echo
    jq . "$tmp/ficha" 2>/dev/null || { cat "$tmp/ficha" 2>/dev/null; echo; }
  } | recorta > "$fichero"
  printf '%-34s %s  %s\n' "$(basename "$fichero" .txt)" "$http" \
    "$( (jq -c '{garantiaMeses}' "$tmp/ficha" 2>/dev/null || true) | cut -c1-40)"
}

corte() {  # corte <fichero>: Surefire, Testcontainers y el resultado de Maven
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time)|Ryuk started|Creating container for image|Container is started' "$1" |
    sed -E 's/^[0-9T:.+-]+ +INFO [0-9]+ --- \[[^]]*\] \[ *main\] /    /' | cut -c1-240 || true
}

# verificar <catalogo|asistente> <nombre> <qué>: ./mvnw verify sin modelo,
# con su tiempo y su recorte.
verificar() {
  local carpeta completo
  if [[ "$1" == catalogo ]]; then carpeta=$PROYECTO; else carpeta=$ASISTENTE; fi
  PASO_TIEMPO=si PASO_MODELO="sin modelo: ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL" \
    paso "$carpeta" "$2" "cd ${carpeta#"$OBRA/cap15/"} && ./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $3)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify
  completo=$(anterior 0)
  siguiente "$2-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso)"
    echo "y el resultado de Maven, cortadas a 240 caracteres."
    echo; corte "$completo"; } > "$fichero"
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

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}

productos() {  # productos <nombre>: GET /productos
  consulta "$1" "curl -s localhost:$PUERTO/productos | jq" \
    sh -c "curl -s localhost:$PUERTO/productos | jq"
}

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 15 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap14/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i fallo espera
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

  echo "El catalogo del capítulo 14"
  git -C "$REPO" archive "$REF" ejemplos/cap14/catalogo ejemplos/documentos/correos \
    ejemplos/documentos/manuales | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap14/catalogo" "$OBRA/cap15/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/correos" "$tmp/ejemplos/documentos/manuales" "$OBRA/documentos/"
  cp "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st" "$tmp/extraer-ficha.st"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap14/catalogo ejemplos/documentos/correos"
    echo "ejemplos/documentos/manuales, copiados a cap15/catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap15/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap15/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  # El PostgreSQL de desarrollo, levantado aparte: Spring Boot no lo para al
  # terminar cada ejecución. Empieza vacío: cinco productos y ninguna alta.
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  echo

  echo "catalogo como servidor MCP"
  cp "$PASOS/catalogo/pom.xml" "$PROYECTO/"
  consulta pom-diff "diff <pom.xml del 14> pom.xml" \
    diff "$tmp/ejemplos/cap14/catalogo/pom.xml" pom.xml
  arrancar catalogo servidor-starter "con spring-ai-starter-mcp-server-webmvc y las @Tool del 12, sin spring.ai.mcp.server.protocol" "" || true
  parar catalogo
  cp "$PASOS/catalogo/HerramientasCatalogo.java" "$PASOS/catalogo/ManualesCatalogo.java" \
    "$PROYECTO/$PAQUETE/"
  arrancar catalogo servidor-mcptool "@McpTool en HerramientasCatalogo y @McpResource en ManualesCatalogo, sin spring.ai.mcp.server.protocol" "" || true
  consulta sse "curl -s -N --max-time 2 localhost:$PUERTO/sse" \
    sh -c "curl -s -N --max-time 2 localhost:$PUERTO/sse; echo; echo \"(curl: \$?)\""
  parar catalogo
  echo

  echo "Transporte y revisión"
  cp "$PASOS/catalogo/application.properties" "$PROYECTO/$RECURSOS/"
  consulta properties-diff "diff <application.properties del 14> src/main/resources/application.properties" \
    diff "$tmp/ejemplos/cap14/catalogo/$RECURSOS/application.properties" "$RECURSOS/application.properties"
  arrancar catalogo servidor-modern "spring.ai.mcp.server.protocol=MODERN" "" || true
  jsonrpc discover server/discover '{}'
  jsonrpc herramientas tools/list '{}'
  jsonrpc plantillas resources/templates/list '{}'
  jsonrpc manual-raton resources/read '{"uri": "manual://catalogo/raton"}' manual://catalogo/raton
  echo

  echo "Un cliente MCP en Spring"
  mkdir -p "$ASISTENTE/.mvn/wrapper" "$ASISTENTE/$PAQUETE_MCP" "$ASISTENTE/$RECURSOS/prompts" \
    "$ASISTENTE/src/test/java/com/ejemplo/asistentemcp"
  cp "$PROYECTO/mvnw" "$PROYECTO/mvnw.cmd" "$PROYECTO/.gitattributes" "$ASISTENTE/"
  cp "$PROYECTO/.mvn/wrapper/maven-wrapper.properties" "$ASISTENTE/.mvn/wrapper/"
  cp "$PASOS/asistente-mcp/pom.xml" "$PASOS/asistente-mcp/.gitignore" "$ASISTENTE/"
  cp "$PASOS/asistente-mcp/application.properties" "$ASISTENTE/$RECURSOS/"
  cp "$PASOS/asistente-mcp/sistema.st" "$ASISTENTE/$RECURSOS/prompts/"
  cp "$PASOS/asistente-mcp/AsistenteMcpApplication.java" "$PASOS/asistente-mcp/PreguntasController.java" \
    "$PASOS/asistente-mcp/Respuesta.java" "$ASISTENTE/$PAQUETE_MCP/"
  cp "$PASOS/asistente-mcp/AsistenteMcpApplicationTests.java" "$ASISTENTE/src/test/java/com/ejemplo/asistentemcp/"
  for clase in RegistroSalidasAdvisor ListaModelos RegistroSalidasConfig; do
    sed 's/^package com\.ejemplo\.catalogo\.asistente;$/package com.ejemplo.asistentemcp;/' \
      "$PROYECTO/$PAQUETE/$clase.java" > "$ASISTENTE/$PAQUETE_MCP/$clase.java"
  done
  siguiente asistente-mcp
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "asistente-mcp, creado en cap15/asistente-mcp: los ficheros de pasos/asistente-mcp;"
    echo "mvnw, mvnw.cmd, .mvn/wrapper/maven-wrapper.properties y .gitattributes,"
    echo "copiados de catalogo; RegistroSalidasAdvisor, ListaModelos y"
    echo "RegistroSalidasConfig, copiados de catalogo con el paquete cambiado"
    echo "(sed 's/^package com.ejemplo.catalogo.asistente;\$/package com.ejemplo.asistentemcp;/')."
    echo "Ficheros (find cap15/asistente-mcp -type f | sort):"
    (cd "$OBRA" && find cap15/asistente-mcp -type f | sort)
    echo
    echo "diff <RegistroSalidasAdvisor.java de catalogo> <el de asistente-mcp>:"
    diff "$PROYECTO/$PAQUETE/RegistroSalidasAdvisor.java" "$ASISTENTE/$PAQUETE_MCP/RegistroSalidasAdvisor.java" || true
  } > "$fichero"
  guardado
  arrancar asistente asistente "conectado a catalogo, con MODERN" "" || true
  pregunta pregunta "$PREGUNTA"

  # El cliente MODERN contra catalogo en STREAMABLE, la revisión anterior.
  parar catalogo
  arrancar catalogo servidor-streamable "spring.ai.mcp.server.protocol=STREAMABLE por argumento" \
    "--spring.ai.mcp.server.protocol=STREAMABLE" || true
  consulta initialize "curl -s -i localhost:$PUERTO/mcp -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' -d '{\"jsonrpc\": \"2.0\", \"id\": 1, \"method\": \"initialize\", \"params\": {\"protocolVersion\": \"2025-11-25\", \"capabilities\": {}, \"clientInfo\": {\"name\": \"curl\", \"version\": \"8\"}}}'" \
    curl -s -i "localhost:$PUERTO/mcp" -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
      -d '{"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "curl", "version": "8"}}}'
  pregunta cruce "$PREGUNTA"
  parar catalogo

  # El servidor parado al arrancar el cliente, y cuando vuelve.
  parar asistente
  arrancar asistente asistente-sin-servidor "con catalogo parado" "" || true
  pregunta parado "$PREGUNTA"
  fallo=$(date +%s)
  arrancar catalogo servidor-vuelve "MODERN, otra vez" "" || true
  PREGUNTA_NOTA="Segundos desde la pregunta con catalogo parado (date +%s): $(($(date +%s) - fallo)); spring.ai.mcp.client.modern.unreachable-cool-down, 30 s por defecto" \
    pregunta espera "$PREGUNTA"
  espera=$((fallo + 31 - $(date +%s)))
  if [[ "$espera" -gt 0 ]]; then sleep "$espera"; fi
  PREGUNTA_NOTA="Segundos desde la pregunta con catalogo parado (date +%s): $(($(date +%s) - fallo))" \
    pregunta vuelve "$PREGUNTA"

  # Una herramienta renombrada en el servidor, con la lista guardada.
  parar catalogo
  arrancar catalogo servidor-lista-guardada "la lista de herramientas, guardable cinco minutos por cualquiera" \
    "$LISTA_GUARDADA" || true
  pregunta lista-guardada "$PREGUNTA"
  parar catalogo
  cp "$PASOS/catalogo/HerramientasCatalogo-renombrada.java" "$PROYECTO/$PAQUETE/HerramientasCatalogo.java"
  arrancar catalogo servidor-renombrada "buscarProductos publicada como buscarPorPrecio, con la lista guardable cinco minutos" \
    "$LISTA_GUARDADA" || true
  pregunta renombrada "$PREGUNTA"
  parar catalogo
  parar asistente
  arrancar catalogo servidor-renombrada-sin-lista "buscarPorPrecio, sin guardar la lista" "" || true
  arrancar asistente asistente-de-nuevo "otro proceso, sin la lista guardada" "" || true
  pregunta renombrada-sin-lista "$PREGUNTA"
  parar catalogo
  cp "$PASOS/catalogo/HerramientasCatalogo.java" "$PROYECTO/$PAQUETE/"
  arrancar catalogo servidor-final "HerramientasCatalogo final, MODERN" "" || true

  # Dos herramientas con el mismo nombre, una local y otra remota.
  parar asistente
  cp "$PASOS/asistente-mcp/HerramientasLocales.java" "$ASISTENTE/$PAQUETE_MCP/"
  cp "$PASOS/asistente-mcp/PreguntasController-con-locales.java" "$ASISTENTE/$PAQUETE_MCP/PreguntasController.java"
  arrancar asistente asistente-locales "con HerramientasLocales y el prefijo catalogo_ de las remotas" "" || true
  pregunta locales "$PREGUNTA"
  parar asistente
  cp "$PASOS/asistente-mcp/NombresSinPrefijo.java" "$ASISTENTE/$PAQUETE_MCP/"
  arrancar asistente asistente-sin-prefijo "con HerramientasLocales y las remotas sin prefijo" "" || true
  pregunta sin-prefijo "$PREGUNTA"
  parar asistente
  rm -f "$ASISTENTE/$PAQUETE_MCP/HerramientasLocales.java" "$ASISTENTE/$PAQUETE_MCP/NombresSinPrefijo.java"
  cp "$PASOS/asistente-mcp/PreguntasController.java" "$ASISTENTE/$PAQUETE_MCP/"
  parar catalogo

  # Cap15Test y las pruebas de los dos proyectos.
  cp "$PASOS/catalogo/Cap15Test.java" "$PROYECTO/$PRUEBAS/"
  verificar catalogo verify "con Cap15Test"
  verificar asistente verify-asistente "asistente-mcp"
  echo

  echo "Qué se expone y qué no"
  cp "$PASOS/catalogo/HerramientasAltaDirecta.java" "$PASOS/catalogo/AltaPorMcp.java" "$PROYECTO/$PAQUETE/"
  arrancar catalogo servidor-alta-directa "con HerramientasAltaDirecta publicada por AltaPorMcp" "" || true
  jsonrpc herramientas-con-alta tools/list '{}'
  jsonrpc alta-por-mcp tools/call '{"name": "crearProducto", "arguments": {"ficha": {"nombre": "Webcam Full HD 1080p", "precio": 45.0, "iva": "aparte", "unidades": 60, "garantiaMeses": 24}}}' crearProducto
  # Dónde escucha catalogo (server.address=127.0.0.1) y el mismo alta con la
  # cabecera Origin de una página abierta en el navegador.
  consulta escucha "lsof -nP -iTCP:$PUERTO -sTCP:LISTEN | awk '{print \$1, \$5, \$8, \$9, \$10}' (sin PID, USER, FD, DEVICE ni SIZE/OFF)" \
    sh -c "lsof -nP -iTCP:$PUERTO -sTCP:LISTEN | awk '{print \$1, \$5, \$8, \$9, \$10}'"
  ORIGEN=http://localhost:3000 jsonrpc alta-con-origin tools/call '{"name": "crearProducto", "arguments": {"ficha": {"nombre": "Webcam Full HD 1080p", "precio": 45.0, "iva": "aparte", "unidades": 60, "garantiaMeses": 24}}}' crearProducto
  productos productos-alta
  ficha ficha-antes
  parar catalogo
  rm -f "$PROYECTO/$PAQUETE/HerramientasAltaDirecta.java" "$PROYECTO/$PAQUETE/AltaPorMcp.java"
  cp "$PASOS/catalogo/prompts/extraer-ficha-sin-garantia.st" "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st"
  consulta prompt-diff "diff <prompts/extraer-ficha.st del 14> src/main/resources/prompts/extraer-ficha.st" \
    diff "$tmp/extraer-ficha.st" "$RECURSOS/prompts/extraer-ficha.st"
  arrancar catalogo servidor-sin-garantia "con el cambio de una línea en prompts/extraer-ficha.st" "" || true
  ficha ficha-despues
  parar catalogo
  verificar catalogo verify-sin-garantia "con el cambio de una línea en prompts/extraer-ficha.st"
  cp "$tmp/extraer-ficha.st" "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st"
  echo

  echo "Lo que ha costado"
  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  mkdir -p "$SALIDAS/registro-salidas/catalogo" "$SALIDAS/registro-salidas/asistente-mcp"
  if [[ -d "$PROYECTO/salidas" ]]; then
    cp -R "$PROYECTO/salidas/." "$SALIDAS/registro-salidas/catalogo/"
    rm -rf "${PROYECTO:?}/salidas"
  fi
  if [[ -d "$ASISTENTE/salidas" ]]; then
    cp -R "$ASISTENTE/salidas/." "$SALIDAS/registro-salidas/asistente-mcp/"
    rm -rf "${ASISTENTE:?}/salidas"
  fi
  echo "Salidas de RegistroSalidasAdvisor: $(find "$SALIDAS/registro-salidas/catalogo" -name '*.json' | wc -l | tr -d ' ') de catalogo y $(find "$SALIDAS/registro-salidas/asistente-mcp" -name '*.json' | wc -l | tr -d ' ') de asistente-mcp, copiadas a salidas/registro-salidas/"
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
  echo "Pruebas de catalogo: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$(ls "$SALIDAS"/[0-9]*-verify.txt | tail -1)" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  echo "Pruebas de asistente-mcp: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$(ls "$SALIDAS"/[0-9]*-verify-asistente.txt | tail -1)" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  comparar || true
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=${PIPESTATUS[0]}
set -e
recorta < "$tmp/terminal.txt" > "$SALIDAS/terminal.txt"

if grep -rqF -- "$OPENROUTER_API_KEY" "$SALIDAS"; then
  rm -rf "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl "${SALIDAS:?}/registro-salidas"
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
