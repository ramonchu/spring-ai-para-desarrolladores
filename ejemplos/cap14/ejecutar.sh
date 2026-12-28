#!/usr/bin/env bash
# ejemplos/cap14/ejecutar.sh — los pasos del capítulo 14 en el orden del
# texto: el cierre del 13 otra vez (la petición mixta, con el correo 01 y
# la reclamación del ratón, por el bucle de herramientas del 13, sobre la
# base sin webcam, para comparar su coste con el de los patrones en la
# misma ejecución); encadenar (AltaEncadenada, con sus cuatro pasos:
# clasificar, extraer la ficha, comprobar si existe y proponer el alta;
# Cuenta y CuentaAdvisor, que cuentan llamadas y tokens; BandejaProveedores
# con el perfil bandeja, en serie, con el correo 01); enrutar
# (EnrutadorPeticiones y POST /asistente/peticiones enrutando: la ingesta
# de los manuales y las políticas, la petición mixta dividida, el alta
# confirmada, una consulta, «¿Qué tiempo hará mañana en Palma?» con la
# categoría «otra» y sin ella); en paralelo (LimitePorMinuto, el semáforo
# de 20 llamadas por minuto; BandejaProveedores con los diez correos en
# serie, en paralelo con hilos virtuales y en paralelo sin semáforo);
# comprobar y repetir (FichasComprobadas, el evaluador-optimizador, con
# los diez correos en paralelo, con el semáforo, y con un evaluador que
# pide los cinco campos, con el correo 05); ./mvnw verify del estado final con Cap14Test; lo que ha
# costado y la tabla del coste de cada patrón.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, Docker con Compose (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY. El modelo de
# chat, nvidia/nemotron-3.5-super-vl:free, es gratuito y cuenta en el
# límite diario de peticiones (unas 110 en este guion, una por llamada al
# modelo; la tabla de salidas/NN-patrones.txt da las de cada paso) y en el
# de 20 por minuto. El de embeddings, intfloat/multilingual-e5-large, es
# el único de pago: la ingesta de los manuales y las políticas y la
# pregunta de la reclamación (dos peticiones, menos de una milésima de
# dólar). La clave no se escribe en ningún fichero: al
# terminar, el guion la busca en salidas/ y, si estuviera, las borra todas.
#
# Las pausas: antes de cada tanda de BandejaProveedores y de
# FichasComprobadas el guion espera PAUSA segundos (por defecto 61), para
# que las llamadas del paso anterior no cuenten en el minuto del límite de
# OpenRouter: cada tanda es otro proceso, y el semáforo de catalogo solo
# ve las suyas. Las tres tandas de la sección «En paralelo» son de la
# misma ejecución del guion, no del mismo proceso.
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
# los cinco productos de V2 a V4 y alta_pendiente sin filas: ni la webcam
# ni las altas del 13. Los contenedores de Testcontainers los borra Ryuk.
# ~/.testcontainers.properties de esta máquina apaga Ryuk; el guion lo
# enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector, y
# con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap14 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap13/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 13, no el árbol de trabajo. Va a OBRA/cap14/catalogo, y los
# correos, los manuales y las políticas de ejemplos/documentos del mismo
# commit, a OBRA/documentos (../../documentos desde catalogo). Sobre esa
# copia aplica los pasos con las órdenes del texto (./mvnw spring-boot:run,
# con el perfil bandeja o como servidor web, docker compose, psql dentro
# del contenedor, curl, ./mvnw verify) y con los ficheros de pasos/, en
# este orden: Cuenta.java, CuentaAdvisor.java, AltaEncadenada.java,
# PatronesConfig-sin-semaforo.java, BandejaProveedores-serie.java,
# application-bandeja.properties y prompts/clasificar-correo.st;
# EnrutadorPeticiones.java, RespuestaEnrutada.java,
# PeticionesController.java y prompts/enrutar.st;
# EnrutadorPeticiones-sin-otra.java y prompts/enrutar-sin-otra.st, y otra
# vez los finales; LimitePorMinuto.java, PatronesConfig.java,
# application.properties y BandejaProveedores-sin-comprobar.java;
# FichasComprobadas.java, prompts/comprobar-ficha.st y
# BandejaProveedores.java; prompts/comprobar-ficha-todos.st, y otra vez el
# final; Cap14Test.java. Los ficheros sin sufijo son los finales; cada
# «-sufijo» va con su nombre sin él. No lee ni escribe
# ejemplos/cap14/catalogo. Al final compara OBRA/cap14/catalogo con
# ejemplos/cap14/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Maven no rehace ningún
# bloqueo de dependencias: el capítulo no añade ninguna (ScopedValue,
# Semaphore y los hilos virtuales son de Java 25; el resto, de Spring AI y
# Spring Boot, que ya estaban).
#
# catalogo arranca como servidor web en el puerto PUERTO (por defecto
# 8080, por SERVER_PORT); el guion se para si está ocupado. Las llamadas
# al proveedor pasan por registro.py, en 127.0.0.1, que las reenvía a
# https://openrouter.ai sin cambiar ruta, cuerpo ni clave, corta cualquier
# modelo que no acabe en :free y no sea intfloat/multilingual-e5-large, y
# guarda cada petición y su respuesta, sin la cabecera Authorization, en
# salidas/registro.jsonl, con el momento en que llegó. Antes de la primera
# petición y al final lee el uso de la clave en /api/v1/key, y sale con
# error si ha subido más de TOPE dólares (por defecto 1, el límite que
# tiene además la propia clave del libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real; las ejecuciones de ./mvnw spring-boot:run y las
# de ./mvnw verify, además, en NN-nombre-recortada.txt, sin las líneas de
# Maven (la cabecera de cada recorte dice qué quita). Cada petición a
# POST /asistente/peticiones lleva en la cabecera lo que vio registro.py
# (cada petición al modelo con sus mensajes, las herramientas del cuerpo,
# las llamadas que pidió el modelo y los resultados que volvieron) y,
# aparte, NN-nombre-ejecutadas.txt, las líneas que escribieron
# HerramientasCatalogo y HerramientasAlta. Cada ejecución con el perfil
# bandeja lleva NN-nombre-peticiones.txt: lo que vio registro.py durante
# la ejecución, con cuántas peticiones al modelo iban a la vez como mucho y
# cuántas empezaron en el minuto más cargado. Los identificadores de las
# altas pendientes son los de la clave de idempotencia del 13: no cambian
# entre ejecuciones. Lo que guarda RegistroSalidasAdvisor (una carpeta
# salidas/AAAA-MM-DD/ dentro de catalogo, también en las pruebas) se copia
# al terminar a salidas/registro-salidas/. Las rutas de OBRA se cambian por
# «…», la carpeta personal por «~» (también en las cabeceras) y el usuario
# de la máquina por «…». Lo que escribe en la terminal queda en
# salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap14}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
# Si no es el 8080, la cabecera de cada arranque lo dice: el registro de
# Tomcat da ese puerto.
puerto_web=""
[[ "$PUERTO" == 8080 ]] || puerto_web="SERVER_PORT=$PUERTO"
TOPE=${TOPE:-1}
PAUSA=${PAUSA:-61}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
EMBEDDINGS=intfloat/multilingual-e5-large
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/cap14/catalogo
PAQUETE=src/main/java/com/ejemplo/catalogo
ASISTENTE=$PAQUETE/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo
RECURSOS=src/main/resources
DES=compose-desarrollo.yaml
CORREOS=../../documentos/correos
USUARIO=lucia.ferrer
# Las peticiones, escritas para el libro; la mixta, la del cierre del 13,
# lleva detrás el texto del correo 01 de ejemplos/documentos/correos.
MIXTA="Comprueba si la webcam de este correo ya está en el catálogo y dala de alta solo si no está. Además, una clienta reclama porque su ratón inalámbrico ha dejado de funcionar a los 14 meses de comprarlo: ¿lo cubre la garantía?"
CONSULTA="¿Cuánto cuesta el teclado?"
OTRA="¿Qué tiempo hará mañana en Palma?"
NINGUNA=00000000-0000-0000-0000-000000000000
recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap14|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap14/catalogo frente a ejemplos/cap14/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap14/catalogo" 2>/dev/null; then
    echo "ejemplos/cap14/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap14/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap14/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap14/catalogo de $REF> …/cap14/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap14/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap14/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "${tmp:?}"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap14/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap14/catalogo de $REF: hay diferencias" \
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
for ruta in ejemplos/cap13/catalogo/pom.xml ejemplos/documentos/correos/01-webcam.txt \
    ejemplos/documentos/politicas/garantia.md ejemplos/documentos/manuales/3-raton.md; do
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
trap 'parar_procesos; limpiar_docker; rm -rf "${tmp:?}"' EXIT
mkdir -p "$SALIDAS"
rm -f "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl
rm -rf "${SALIDAS:?}/registro-salidas"
rm -rf "${OBRA:?}"
mkdir -p "$OBRA/cap14"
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
      (if .peticion.input then "  Textos del cuerpo (input): \(.peticion.input | if type == "array" then length else 1 end)" else empty end),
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
      elif $r.data then
        "  Respuesta: \($r.data | length) vectores; tokens: \($r.usage.prompt_tokens) de entrada; coste: \($r.usage.cost)"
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

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/cap14/catalogo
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
# Maven, en OBRA/cap14/catalogo, con su cabecera y su código de salida.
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
# (y la orden con la que se construye, en PETICION_ORDEN), con la cabecera
# X-Usuario si CON_USUARIO=si, con el código HTTP, el tiempo, lo que vio
# registro.py y la respuesta (el JSON, con jq si lo es). Después, en
# NN-nombre-ejecutadas.txt, las líneas de HerramientasCatalogo y de
# HerramientasAlta que escribió catalogo mientras tanto. La respuesta
# queda en $tmp/respuesta para el paso siguiente.
peticion() {
  local nombre=$1 texto=$2 cuerpo=${3:-} antes medida http seg orden desde
  local ruta=/asistente/peticiones usuario=""
  local cabeceras=(-H 'Content-Type: text/plain')
  if [[ "${CON_USUARIO:-}" == si ]]; then
    cabeceras+=(-H "X-Usuario: $USUARIO")
    usuario=" -H 'X-Usuario: $USUARIO'"
  fi
  if [[ -n "$cuerpo" ]]; then
    orden="$PETICION_ORDEN | curl -s localhost:$PUERTO$ruta -H 'Content-Type: text/plain'$usuario --data-binary @-"
  else
    orden="curl -s localhost:$PUERTO$ruta -H 'Content-Type: text/plain'$usuario -d '$texto'"
    cuerpo="$tmp/cuerpo"
    printf '%s' "$texto" > "$cuerpo"
  fi
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  desde=$(($(wc -l < "$log") + 1))
  rm -f "$tmp/respuesta"
  medida=$(curl -s "localhost:$PUERTO$ruta" --max-time "${PETICION_MAXIMO:-1800}" \
    "${cabeceras[@]}" --data-binary @"$cuerpo" \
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
    echo "HerramientasCatalogo y de HerramientasAlta (grep -E"
    echo "'HerramientasCatalogo|HerramientasAlta'), con el hilo entre corchetes y sin"
    echo "la fecha, el proceso ni el nombre de la clase."
    echo
    tail -n +"$desde" "$log" | grep -E 'HerramientasCatalogo|HerramientasAlta' | recorta |
      sed -E 's/^[0-9]{4}-[0-9-]+T[0-9:.]+[+-][0-9:]+ +([A-Z]+) [0-9]+ --- \[catalogo\] (\[[^]]*\]) [^:]+: /\1 \2 /' || true
  } > "$fichero"
  guardado
}

# correo <nombre> <petición> <fichero del correo>: la petición con el texto
# del correo detrás, tras una línea en blanco, como en el cierre del 12.
correo() {
  PETICION_ORDEN="{ echo '$2'; echo; cat $CORREOS/$3; }"
  { echo "$2"; echo; cat "$OBRA/documentos/correos/$3"; } > "$tmp/con-correo"
  peticion "$1" "$2" "$tmp/con-correo"
}

# alta_propuesta: el id del alta pendiente que devolvió la última llamada a
# proponerAlta de la última petición (vacío si no hubo ninguna).
alta_propuesta() {
  jq -r '[.llamadas[]? | select(.herramienta == "proponerAlta")
    | .resultado.id? // empty] | last // empty' "$tmp/respuesta" 2>/dev/null || true
}

# decision <nombre> <id> <confirmar|rechazar>: POST
# /asistente/confirmaciones/{id} con la decisión, el código HTTP y la
# respuesta.
decision() {
  local nombre=$1 id=$2 valor=$3 http
  local ruta="/asistente/confirmaciones/$id" cuerpo="{\"decision\": \"$valor\"}"
  siguiente "$nombre"
  rm -f "$tmp/decision"
  http=$(curl -s -X POST "localhost:$PUERTO$ruta" -H 'Content-Type: application/json' \
    -d "$cuerpo" -o "$tmp/decision" -w '%{http_code}') || true
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s -X POST localhost:$PUERTO$ruta -H 'Content-Type: application/json' -d '$cuerpo'"
    echo "Respuesta de catalogo: HTTP $http"
    echo
    jq . "$tmp/decision" 2>/dev/null || { cat "$tmp/decision" 2>/dev/null; echo; }
  } | recorta > "$fichero"
  printf '%-34s %s  %s\n' "$(basename "$fichero" .txt)" "$http" \
    "$( (cat "$tmp/decision" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

# psql_en <nombre> <SQL>: psql dentro del contenedor (-T, porque el guion
# no tiene terminal; la cabecera da la orden como la escribe el lector).
psql_en() {
  consulta "$1" "docker compose -f $DES exec db psql -U catalogo -c \"$2\"" \
    docker compose -f "$DES" exec -T db psql -U catalogo -c "$2"
}

productos() {  # productos <nombre>: GET /productos
  consulta "$1" "curl -s localhost:$PUERTO/productos | jq" \
    sh -c "curl -s localhost:$PUERTO/productos | jq"
}

ALTAS="SELECT left(id::text, 8) AS id, nombre, precio, iva, unidades, garantia_meses, solicitante, estado, producto_id FROM alta_pendiente ORDER BY creada"

# a_la_vez <desde>: de las peticiones que vio registro.py desde la línea
# <desde>, cuántas al modelo de chat iban a la vez como mucho, cuántas
# empezaron en el minuto más cargado (60 s contados desde cada una), de la
# primera a la última, y una línea por petición: cuándo llegó (segundos
# desde la primera), cuánto tardó, el código HTTP y el principio de su
# primer mensaje.
a_la_vez() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" | python3 -c '
import json, sys
filas = [json.loads(l) for l in sys.stdin]
chat = [r for r in filas if r["metodo"] == "POST" and r["ruta"].endswith("/chat/completions")]
otras = [r for r in filas if r["metodo"] == "POST" and r["ruta"].endswith("/embeddings")]
def coma(x):
    return f"{x:.1f}".replace(".", ",")
if not chat:
    print("Peticiones al modelo de chat: 0")
    sys.exit()
tramos = [(r["inicio_s"], r["inicio_s"] + r["ms"] / 1000) for r in chat]
cero = min(t[0] for t in tramos)
fin = max(t[1] for t in tramos)
sucesos = sorted([(a, 1) for a, _ in tramos] + [(b, -1) for _, b in tramos],
                 key=lambda s: (s[0], s[1]))
dentro = maximo = 0
for _, paso in sucesos:
    dentro += paso
    maximo = max(maximo, dentro)
inicios = sorted(a for a, _ in tramos)
minuto = max(sum(1 for b in inicios if a <= b < a + 60) for a in inicios)
print(f"Peticiones al modelo de chat: {len(chat)}; de la primera a la última respuesta: {coma(fin - cero)} s")
print(f"A la vez, como mucho: {maximo}; en el minuto más cargado empezaron {minuto}")
if otras:
    print(f"Peticiones de embeddings: {len(otras)}")
for r in sorted(chat, key=lambda r: r["inicio_s"]):
    texto = ((r["peticion"].get("messages") or [{}])[0].get("content") or "")
    texto = texto.split("\n")[0][:44]
    desde = coma(r["inicio_s"] - cero)
    dura = coma(r["ms"] / 1000)
    codigo = r["codigo"]
    print(f"  +{desde:>6} s  {dura:>5} s  HTTP {codigo}  «{texto}…»")
'
}

# perfil <nombre> <qué se ve> <argumentos>: ./mvnw spring-boot:run con el
# perfil bandeja (no abre ningún puerto), con su tiempo; el recorte sin las
# líneas de Maven, y NN-nombre-peticiones.txt con lo que vio registro.py.
perfil() {
  local nombre=$1 que=$2 argumentos=$3 completo desde
  local maven=(./mvnw spring-boot:run -Dspring-boot.run.profiles=bandeja
    "-Dspring-boot.run.arguments=$argumentos")
  desde=$(($(lineas_registro) + 1))
  PASO_TIEMPO=si PASO_MODELO=resumen paso "$nombre" \
    "./mvnw spring-boot:run -Dspring-boot.run.profiles=bandeja \"-Dspring-boot.run.arguments=$argumentos\" (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS, PROVEEDOR_URL=$via, registro.py, que reenvía a $URL; $que)" \
    env "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" "PROVEEDOR_URL=$via" \
    "${maven[@]}"
  completo=$(anterior 0)
  siguiente "$nombre-recortada"
  { echo "Recorte de $(basename "$completo"): lo que escribe BandejaProveedores,"
    echo "sin las líneas de Maven (salvo BUILD FAILURE) ni las de la pila de"
    echo "llamadas que empiezan por «at »."
    echo
    recorta < "$tmp/salida" |
      grep -v -E '^\[(INFO|WARNING)\]|^\[ERROR\] [^B]|^\[ERROR\] *$|^[[:space:]]+at |^[[:space:]]+\.\.\. [0-9]+ (more|common frames omitted)$' || true; } > "$fichero"
  guardado
  siguiente "$nombre-peticiones"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "De salidas/registro.jsonl, lo que vio registro.py durante $(basename "$completo")."
    echo
    a_la_vez "$desde"
    echo
    visto "$desde"; } | recorta > "$fichero"
  guardado
  marca "$nombre" "$desde"
}

# marca <paso> <desde>: las líneas de registro.jsonl de un paso, para la
# tabla del coste de cada patrón.
marca() {
  printf '%s\t%s\t%s\n' "$1" "$2" "$(lineas_registro)" >> "$tmp/marcas"
}

# pausa: espera PAUSA segundos, para que el paso siguiente empiece con el
# minuto del límite de OpenRouter vacío (cabecera del guion).
pausa() {
  echo "Pausa de $PAUSA s, para que no cuenten las llamadas del paso anterior"
  sleep "$PAUSA"
}

# alta_enrutada: el id del alta pendiente de la parte «alta» de la última
# respuesta enrutada (vacío si no la hay).
alta_enrutada() {
  jq -r '[.partes[]? | select(.categoria == "alta") | .resultado.alta.id? // empty]
    | first // empty' "$tmp/respuesta" 2>/dev/null || true
}

# patrones: de salidas/registro.jsonl, por cada paso marcado, las
# peticiones al modelo de chat, las que dieron HTTP 200, los tokens, las de
# embeddings, los segundos de la primera petición a la última respuesta y
# cuántas iban a la vez como mucho.
patrones() {
  python3 - "$tmp/marcas" "$SALIDAS/registro.jsonl" <<'PY'
import json, sys
filas = [json.loads(l) for l in open(sys.argv[2], encoding="utf-8")]
def coma(x):
    return f"{x:.1f}".replace(".", ",")
print(f"{'Paso':<22}{'Chat':>5}{'HTTP 200':>9}{'Entrada':>9}{'Salida':>8}"
      f"{'Embed.':>7}{'Segundos':>10}{'A la vez':>9}")
for linea in open(sys.argv[1], encoding="utf-8"):
    paso, desde, hasta = linea.rstrip("\n").split("\t")
    tramo = filas[int(desde) - 1:int(hasta)]
    chat = [r for r in tramo if r["metodo"] == "POST" and r["ruta"].endswith("/chat/completions")]
    emb = [r for r in tramo if r["metodo"] == "POST" and r["ruta"].endswith("/embeddings")]
    entrada = salida = 0
    for r in chat:
        try:
            uso = json.loads(r["respuesta"]).get("usage") or {}
        except ValueError:
            uso = {}
        entrada += uso.get("prompt_tokens") or 0
        salida += uso.get("completion_tokens") or 0
    tramos = [(r["inicio_s"], r["inicio_s"] + r["ms"] / 1000) for r in chat + emb]
    span = (max(b for _, b in tramos) - min(a for a, _ in tramos)) if tramos else 0
    sucesos = sorted([(a, 1) for a, _ in tramos] + [(b, -1) for _, b in tramos],
                     key=lambda s: (s[0], s[1]))
    dentro = maximo = 0
    for _, d in sucesos:
        dentro += d
        maximo = max(maximo, dentro)
    ok = sum(1 for r in chat if r["codigo"] == 200)
    print(f"{paso:<22}{len(chat):>5}{ok:>9}{entrada:>9}{salida:>8}{len(emb):>7}"
          f"{coma(span):>10}{maximo:>9}")
PY
}

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 14 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})'); $(docker compose version)"
  echo "catalogo de partida: ejemplos/cap13/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i id desde
  uso_antes=$(uso_clave)
  : > "$tmp/marcas"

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

  echo "El catalogo del capítulo 13"
  git -C "$REPO" archive "$REF" ejemplos/cap13/catalogo ejemplos/documentos/correos \
    ejemplos/documentos/manuales ejemplos/documentos/politicas | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap13/catalogo" "$OBRA/cap14/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/correos" "$tmp/ejemplos/documentos/manuales" \
    "$tmp/ejemplos/documentos/politicas" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap13/catalogo ejemplos/documentos/correos"
    echo "ejemplos/documentos/manuales ejemplos/documentos/politicas, copiados a"
    echo "cap14/catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap14/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap14/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  # El PostgreSQL de desarrollo, levantado aparte: Spring Boot no lo para al
  # terminar cada ejecución. Empieza vacío: cinco productos y ninguna alta.
  consulta levantar "docker compose -f $DES up -d --wait" docker compose -f "$DES" up -d --wait
  export CON_USUARIO=si
  echo

  echo "El cierre del 13, otra vez"
  arranque servidor-13 "el catalogo del 13, sin cambios" ""
  desde=$(($(lineas_registro) + 1))
  correo mixta-13 "$MIXTA" 01-webcam.txt
  marca "bucle del 13 (mixta)" "$desde"
  psql_en altas-13 "$ALTAS"
  parar
  echo

  echo "Encadenar"
  cp "$PASOS/Cuenta.java" "$PASOS/CuentaAdvisor.java" "$PASOS/AltaEncadenada.java" \
    "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/PatronesConfig-sin-semaforo.java" "$PROYECTO/$ASISTENTE/PatronesConfig.java"
  cp "$PASOS/BandejaProveedores-serie.java" "$PROYECTO/$ASISTENTE/BandejaProveedores.java"
  cp "$PASOS/application-bandeja.properties" "$PROYECTO/$RECURSOS/"
  cp "$PASOS/prompts/clasificar-correo.st" "$PROYECTO/$RECURSOS/prompts/"
  perfil encadenado "AltaEncadenada con el correo 01, en serie" "serie 01-webcam.txt"
  psql_en altas-encadenado "$ALTAS"
  echo

  echo "Enrutar"
  cp "$PASOS/EnrutadorPeticiones.java" "$PASOS/RespuestaEnrutada.java" \
    "$PASOS/PeticionesController.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/prompts/enrutar.st" "$PROYECTO/$RECURSOS/prompts/"
  arranque servidor-enrutado "POST /asistente/peticiones con EnrutadorPeticiones" ""
  desde=$(($(lineas_registro) + 1))
  PASO_MODELO=resumen consulta ingesta "curl -s -X POST localhost:$PUERTO/asistente/ingesta | jq" \
    sh -c "curl -s -X POST localhost:$PUERTO/asistente/ingesta | jq"
  marca "ingesta" "$desde"
  desde=$(($(lineas_registro) + 1))
  correo enrutada "$MIXTA" 01-webcam.txt
  marca "enrutado (mixta)" "$desde"
  id=$(alta_enrutada)
  psql_en altas-enrutada "$ALTAS"
  decision confirmar "${id:-$NINGUNA}" confirmar
  productos productos-confirmada
  desde=$(($(lineas_registro) + 1))
  peticion consulta "$CONSULTA"
  marca "enrutado (consulta)" "$desde"
  desde=$(($(lineas_registro) + 1))
  peticion otra "$OTRA"
  marca "enrutado (otra)" "$desde"
  parar
  cp "$PASOS/EnrutadorPeticiones-sin-otra.java" "$PROYECTO/$ASISTENTE/EnrutadorPeticiones.java"
  cp "$PASOS/prompts/enrutar-sin-otra.st" "$PROYECTO/$RECURSOS/prompts/enrutar.st"
  arranque servidor-sin-otra "EnrutadorPeticiones sin la categoría otra" ""
  desde=$(($(lineas_registro) + 1))
  peticion sin-otra "$OTRA"
  marca "enrutado sin otra" "$desde"
  parar
  cp "$PASOS/EnrutadorPeticiones.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/prompts/enrutar.st" "$PROYECTO/$RECURSOS/prompts/"
  echo

  echo "En paralelo"
  cp "$PASOS/LimitePorMinuto.java" "$PASOS/PatronesConfig.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/application.properties" "$PROYECTO/$RECURSOS/"
  cp "$PASOS/BandejaProveedores-sin-comprobar.java" "$PROYECTO/$ASISTENTE/BandejaProveedores.java"
  pausa
  perfil serie "los diez correos, en serie, con el semáforo" "serie"
  pausa
  perfil paralelo "los diez correos, un hilo virtual por correo, con el semáforo" "paralelo"
  pausa
  perfil sin-semaforo "los diez correos en paralelo, con asistente.modelo.peticiones-por-minuto=0" \
    "paralelo --asistente.modelo.peticiones-por-minuto=0"
  psql_en altas-bandeja "$ALTAS"
  echo

  echo "Comprobar y repetir"
  cp "$PASOS/FichasComprobadas.java" "$PASOS/BandejaProveedores.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/prompts/comprobar-ficha.st" "$PROYECTO/$RECURSOS/prompts/"
  pausa
  perfil comprobar "FichasComprobadas con los diez correos, en paralelo" "comprobar"
  cp "$PASOS/prompts/comprobar-ficha-todos.st" "$PROYECTO/$RECURSOS/prompts/comprobar-ficha.st"
  pausa
  perfil comprobar-todos "un evaluador que pide los cinco campos, con el correo 05" \
    "comprobar 05-altavoz.txt"
  cp "$PASOS/prompts/comprobar-ficha.st" "$PROYECTO/$RECURSOS/prompts/"
  echo

  echo "El estado final"
  cp "$PASOS/Cap14Test.java" "$PROYECTO/$PRUEBAS/asistente/"
  verificar verify "con Cap14Test"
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
  siguiente patrones
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "De salidas/registro.jsonl, por cada paso: las peticiones al modelo de"
    echo "chat (Chat) y las que dieron HTTP 200, sus tokens de entrada y de salida,"
    echo "las de embeddings (Embed.), los segundos de la primera petición a la"
    echo "última respuesta y cuántas iban a la vez como mucho."
    echo
    patrones; } > "$fichero"
  guardado
  sed -n '7,$p' "$fichero" | sed 's/^/  /'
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
  echo "Pruebas por defecto: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$(ls "$SALIDAS"/[0-9]*-verify.txt | tail -1)" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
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
