#!/usr/bin/env bash
# ejemplos/cap04/ejecutar.sh — los pasos del capítulo 4 en el orden del
# texto: la ficha pedida en prosa, entity(…) y responseEntity(…) con
# FichaProducto, la salida estructurada del proveedor y el máximo de tokens
# corto, la validación contra el esquema y Bean Validation, y los diez
# correos de ejemplos/documentos/correos comparados con esperadas.json.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, red y la clave de la API en OPENROUTER_API_KEY. La clave no
# se escribe en ningún fichero: al terminar, el guion la busca en salidas/
# y, si estuviera, las borra todas.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap04 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap03/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 3, no el árbol de trabajo. Los correos se leen de
# ejemplos/documentos/correos del mismo commit. Sobre esa copia aplica los
# pasos con las órdenes del texto (./mvnw spring-boot:run, curl,
# ./mvnw verify) y con los ficheros de pasos/, en este orden:
# application.properties (con spring.ai.openai.timeout=120s),
# extraer-ficha-1.st, FichasService-1.java y FichasController-1.java (la
# ficha pedida en prosa, con content()); FichaProducto-1.java,
# extraer-ficha.st, FichasService-2.java y FichasController-2.java
# (entity); FichasService-3.java (responseEntity); ModeloFalso.java y
# Cap04Test-1.java (las primeras pruebas); FichasService-proveedor.java (la
# salida estructurada del proveedor) y un maxTokens corto, como pasos que se
# deshacen; FichasService-4.java (validateSchema); pom.xml,
# FichaProducto.java, FichasService.java, FichasController.java y
# Cap04Test.java (null en el esquema, StructuredOutputValidationAdvisor y
# Bean Validation, con sus pruebas, que llegan a la vez porque
# spring-boot:run también las compila); y
# FichasService-proveedor-nulos.java, que se deshace. No
# lee ni escribe ejemplos/cap04/catalogo. Al final compara OBRA/catalogo
# con ejemplos/cap04/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior. Maven no rehace
# ningún bloqueo de dependencias: las versiones salen del pom.xml y de los
# BOM de Spring Boot 4.2.1 y Spring AI 2.1.1.
#
# catalogo arranca en el puerto PUERTO (por defecto 8080, por SERVER_PORT)
# y el guion se para si está ocupado. Las llamadas al modelo pasan por
# registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y guarda cada petición y su respuesta, sin la cabecera
# Authorization, en salidas/registro.jsonl; de ahí salen las cabeceras de
# las salidas del modelo. Los tres lotes de diez correos quedan además en
# salidas/NN-nombre.jsonl, y medir.py los compara con esperadas.json.
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real. Las rutas de OBRA se cambian por «…», la carpeta
# personal por «~» y el usuario de la máquina por «…». Lo que escribe en la
# terminal queda en salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap04}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/catalogo
CORREOS=$OBRA/documentos/correos
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
PROMPTS=src/main/resources/prompts

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap04|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/catalogo frente a ejemplos/cap04/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap04/catalogo" 2>/dev/null; then
    echo "ejemplos/cap04/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap04/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap04/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap04/catalogo de $REF> …/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap04/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap04/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap04/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap04/catalogo de $REF: hay diferencias" \
      "(salidas/final-diff.txt)."
    return 1
  fi
}

if [[ "${1-}" == comparar ]]; then
  comparar
  exit $?
fi

if [[ -z "${OPENROUTER_API_KEY:-}" ]]; then
  echo "Falta la clave: expórtala con export OPENROUTER_API_KEY=… antes de" >&2
  echo "lanzar el guion." >&2
  exit 1
fi
for programa in git curl jq python3 java lsof; do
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
for ruta in ejemplos/cap03/catalogo/pom.xml ejemplos/documentos/correos/esperadas.json; do
  if ! git -C "$REPO" cat-file -e "$REF:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
if lsof -nP -iTCP:"$PUERTO" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "El puerto $PUERTO está ocupado: lanza el guion con PUERTO=<otro libre>." >&2
  exit 1
fi

tmp=$(mktemp -d)
app=""
registro=""
log=""
arranques=0
parar_procesos() {  # catalogo y registro.py (por su grupo de procesos), si siguen vivos
  if [[ -n "$app" ]]; then kill -TERM -- -"$app" 2>/dev/null || true; fi
  if [[ -n "$registro" ]]; then kill -TERM -- -"$registro" 2>/dev/null || true; fi
}
trap 'parar_procesos; rm -rf "$tmp"' EXIT
mkdir -p "$SALIDAS"
rm -f "$SALIDAS"/*.txt "$SALIDAS"/*.jsonl
rm -rf "$OBRA"
mkdir -p "$OBRA"
n=0

# La lista de modelos del día, para las cabeceras: no necesita clave.
curl -s "$URL/models" -o "$tmp/lista.json"
hoy=$(jq -r --arg m "$MODELO" \
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista.json" | sed -n 1p)
if [[ "$hoy" == "no está" ]]; then
  echo "$MODELO ya no está en $URL/models: elige otro gratuito" >&2
  echo "(los que acaban en :free) y cámbialo en MODELO." >&2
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

# visto <desde>: lo que vio registro.py desde la línea <desde> de
# registro.jsonl, con el modelo, las opciones, el formato de respuesta y
# los mensajes del cuerpo.
visto() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -r --slurpfile l "$tmp/lista.json" '
    "Petición que vio registro.py: \(.metodo) \(.ruta), HTTP \(.codigo), en \((.ms / 100 | round) / 10 | tostring | sub("\\."; ",")) s",
    (if .peticion then
      .peticion.model as $m |
      "  Modelo pedido: \($m)",
      "  Identificador fechado: \(([$l[0].data[] | select(.id == $m) | .canonical_slug] | first) // "no está en /api/v1/models")",
      "  Campos del cuerpo: \(.peticion | keys | join(", "))",
      "  Opciones del cuerpo: \([.peticion | to_entries[] | select(.key | IN("max_tokens", "temperature", "seed")) | "\(.key) \(.value)"] | if length == 0 then "ninguna" else join(", ") end)",
      (if .peticion.response_format then
        "  response_format: type \(.peticion.response_format.type), strict \(.peticion.response_format.json_schema.strict // "sin valor"), esquema con required \(.peticion.response_format.json_schema.schema.required // [] | join(", "))"
       else empty end),
      "  Mensajes del cuerpo (sin el salto de línea final, con sangría):",
      (.peticion.messages[] | "    \(.role): \(.content | sub("\n+$"; "") | gsub("\n"; "\n      "))")
     else empty end),
    ((.respuesta | fromjson?) as $r |
      if $r.choices then
        "  finish_reason: \($r.choices[0].finish_reason); tokens: \($r.usage.prompt_tokens) de entrada, \($r.usage.completion_tokens) de salida (\($r.usage.completion_tokens_details.reasoning_tokens // 0) de razonamiento); coste: \($r.usage.cost)",
        "  Contenido de la respuesta: \($r.choices[0].message.content // "null" | gsub("\n"; "\n    "))"
      elif $r.error then "  Error: \($r.error.message)"
      else empty end)'
}

# breve <desde>: una línea por petición que vio registro.py desde <desde>.
breve() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -r '((.respuesta | fromjson?) // {}) as $r |
      "  \(.ruta), HTTP \(.codigo), en \((.ms / 100 | round) / 10 | tostring | sub("\\."; ",")) s" +
      (if $r.choices then "; finish_reason \($r.choices[0].finish_reason); tokens \($r.usage.prompt_tokens) + \($r.usage.completion_tokens) (\($r.usage.completion_tokens_details.reasoning_tokens // 0) de razonamiento); coste \($r.usage.cost)"
       elif $r.error then "; error: \($r.error.message)" else "" end)'
}

lineas_registro() { wc -l < "$SALIDAS/registro.jsonl" | tr -d ' '; }

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/catalogo y
# guarda su salida (también la de error) con la cabecera y el código.
# PASO_MODELO, si está, va a la cabecera; si es «registro», la cabecera
# lleva lo que vio registro.py durante el paso.
paso() {
  local nombre=$1 orden=$2 fichero codigo antes
  shift 2
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  set +e
  (cd "$PROYECTO" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "Código de salida: $codigo"
    if [[ "${PASO_MODELO:-}" == registro ]]; then visto "$antes"
    elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
    echo
    recorta < "$tmp/salida"
  } > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# arrancar <entorno…>: ./mvnw spring-boot:run en segundo plano, con las
# variables indicadas (VAR=valor o -VAR para quitarla), hasta que arranca o
# falla. Cada arranque escribe su propio registro ($log): el Maven del
# arranque anterior aún puede escribir en el suyo mientras se para.
arrancar() {
  local args=() fijar=() i v
  for v in "$@"; do  # env pide las -u antes que las asignaciones
    if [[ "$v" == -* ]]; then args+=(-u "${v#-}"); else fijar+=("$v"); fi
  done
  args+=(${fijar[@]+"${fijar[@]}"})
  arranques=$((arranques + 1))
  log="$tmp/app-$arranques.log"
  set -m
  (cd "$PROYECTO" && exec env ${args[@]+"${args[@]}"} SERVER_PORT="$PUERTO" \
    ./mvnw spring-boot:run) > "$log" 2>&1 &
  app=$!
  set +m
  for i in $(seq 180); do
    grep -q 'Started CatalogoApplication' "$log" && return 0
    grep -q -e 'BUILD FAILURE' -e 'APPLICATION FAILED TO START' "$log" && return 1
    kill -0 "$app" 2>/dev/null || return 1
    sleep 1
  done
  echo "catalogo no ha arrancado en 180 s." >&2
  return 1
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

# registro_app <nombre> <orden en texto> <entorno en texto>: guarda el
# registro de la aplicación que acaba de pararse.
registro_app() {
  local fichero
  siguiente "$1"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $2"
    echo "Entorno: $3"
    echo
    recorta < "$log"
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
}

# orden_ficha <correo>: la orden del texto, desde ejemplos/cap04/catalogo.
orden_ficha() {
  echo "curl -s localhost:$PUERTO/asistente/fichas -H 'Content-Type: text/plain' --data-binary @../../documentos/correos/$1"
}

# post_ficha <correo>: la petición; deja el cuerpo en $tmp/respuesta y
# «código segundos» en medida.
post_ficha() {
  rm -f "$tmp/respuesta"
  medida=$(curl -s "localhost:$PUERTO/asistente/fichas" --max-time 1800 \
    -H 'Content-Type: text/plain' --data-binary @"$CORREOS/$1" \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(awk -v x="${medida#* }" 'BEGIN { printf "%.1f", x }' | tr . ,)
}

# ficha <nombre> <correo> <cómo está arrancado catalogo> [jq]: la petición
# del texto con curl contra catalogo; la cabecera lleva lo que vio
# registro.py. Con jq, el cuerpo de la respuesta pasa por jq, como en la
# orden del texto.
ficha() {
  local nombre=$1 correo=$2 entorno=$3 formato=${4:-} fichero antes orden
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  orden=$(orden_ficha "$correo")
  [[ "$formato" == jq ]] && orden="$orden | jq"
  post_ficha "$correo"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "catalogo: $entorno"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    if [[ "$(lineas_registro)" -ge "$antes" ]]; then
      echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1))"
      visto "$antes"
    else echo "Peticiones que vio registro.py: ninguna (catalogo no llegó a llamar al modelo)"; fi
    echo
    if [[ -f "$tmp/respuesta" ]]; then
      if [[ "$formato" == jq ]] && jq . "$tmp/respuesta" >/dev/null 2>&1; then
        jq . "$tmp/respuesta"
      else
        cat "$tmp/respuesta"; echo
      fi
    fi
  } > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (cat "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

# diez <nombre> <cómo está arrancado catalogo> <qué se mide>: los diez
# correos, uno tras otro, contra POST /asistente/fichas. Guarda
# NN-nombre.jsonl (una línea por correo, para medir.py), NN-nombre.txt (lo
# mismo para leer, con las peticiones de cada correo) y, con medir.py,
# NN-nombre-medida.txt.
diez() {
  local nombre=$1 entorno=$2 que=$3 lote legible antes c codigos inicio
  siguiente "$nombre"
  legible=$fichero
  lote=${fichero%.txt}.jsonl
  : > "$lote"
  inicio=$(date '+%Y-%m-%d %H:%M:%S %z')
  {
    echo "Fecha: $inicio"
    echo "Orden: for c in ../../documentos/correos/[0-9]*.txt; do curl -s localhost:$PUERTO/asistente/fichas -H 'Content-Type: text/plain' --data-binary @\"\$c\"; echo; done"
    echo "catalogo: $entorno"
    echo "Qué se mide: $que"
    echo "Modelo pedido: $MODELO; identificador fechado: $hoy"
    echo
  } > "$legible"
  for c in $(cd "$CORREOS" && ls [0-9][0-9]-*.txt); do
    antes=$(($(lineas_registro) + 1))
    post_ficha "$c"
    codigos=$(tail -n +"$antes" "$SALIDAS/registro.jsonl" | jq -s -c '[.[].codigo]')
    [[ -f "$tmp/respuesta" ]] || : > "$tmp/respuesta"
    jq -n -c --arg correo "$c" --arg http "$http" --arg seg "$seg" \
      --argjson peticiones "$codigos" --rawfile cuerpo "$tmp/respuesta" \
      '{correo: $correo, http: ($http | tonumber), segundos: $seg, peticiones: $peticiones, cuerpo: $cuerpo}' \
      >> "$lote"
    {
      echo "$c: HTTP $http, en $seg s; peticiones que vio registro.py: $(echo "$codigos" | jq length)"
      breve "$antes"
      if jq . "$tmp/respuesta" >/dev/null 2>&1; then jq -c . "$tmp/respuesta"; else cat "$tmp/respuesta"; echo; fi
      echo
    } >> "$legible"
    printf '  %-18s %s %5s s  %s\n' "$c" "$http" "$seg" \
      "$(tr -s '[:space:]' ' ' < "$tmp/respuesta" | cut -c1-40)"
  done
  printf '%-34s guardado\n' "$(basename "$legible" .txt)"
  siguiente "$nombre-medida"
  python3 "$CARPETA/medir.py" "$lote" "$CORREOS/esperadas.json" \
    "Fecha: $inicio
Lote: $(basename "$lote") ($que)
Modelo pedido: $MODELO; identificador fechado: $hoy" > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  grep -E '^(Acertados|Nulos|Fichas enteras|Peticiones)' "$fichero" | sed 's/^/  /'
}

# grep_registro <nombre> <qué> <patrón>: las líneas del registro de la
# aplicación que acaba de pararse que casan con <patrón> (grep -E).
grep_registro() {
  local de
  de=$(basename "$(anterior 0)")
  siguiente "$1"
  { echo "Recorte de $de: $2"
    echo "(grep -E '$3')."
    echo; grep -E -- "$3" "$log" | recorta || true; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
}

principal() {
  set -e
  trap parar_procesos EXIT
  echo "Pasos del capítulo 4 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "catalogo de partida: ejemplos/cap03/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo
  local uso_antes registro_puerto via env_modelo completo
  uso_antes=$(uso_clave)

  # Las llamadas al modelo pasan por registro.py (cabecera del guion).
  registro_puerto=$((18000 + RANDOM % 900 + 100))
  : > "$SALIDAS/registro.jsonl"
  set -m
  python3 "$CARPETA/registro.py" "$registro_puerto" "$SALIDAS/registro.jsonl" \
    > /dev/null 2>&1 &
  registro=$!
  set +m
  sleep 1
  via="http://127.0.0.1:$registro_puerto/api/v1"
  env_modelo="OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; PROVEEDOR_URL=$via (registro.py, que reenvía a https://openrouter.ai/api/v1)"

  echo "El catalogo del capítulo 3"
  git -C "$REPO" archive "$REF" ejemplos/cap03/catalogo ejemplos/documentos/correos | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap03/catalogo" "$OBRA/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/correos" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap03/catalogo ejemplos/documentos/correos,"
    echo "copiados a catalogo/ y documentos/correos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find catalogo documentos -type f | sort):"
    (cd "$OBRA" && find catalogo documentos -type f | sort)
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Por qué la prosa no basta"
  cp "$PASOS/application.properties" "$PROYECTO/src/main/resources/application.properties"
  cp "$PASOS/extraer-ficha-1.st" "$PROYECTO/$PROMPTS/extraer-ficha.st"
  cp "$PASOS/FichasService-1.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  cp "$PASOS/FichasController-1.java" "$PROYECTO/$ASISTENTE/FichasController.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha prosa-webcam 01-webcam.txt "$env_modelo; FichasService con content() y prompts/extraer-ficha.st que pide el JSON en prosa (pasos/extraer-ficha-1.st); spring.ai.openai.timeout=120s"
  ficha prosa-hub 02-hub.txt "$env_modelo; el mismo"
  parar
  echo

  echo "Del texto a un record"
  cp "$PASOS/FichaProducto-1.java" "$PROYECTO/$ASISTENTE/FichaProducto.java"
  cp "$PASOS/extraer-ficha.st" "$PROYECTO/$PROMPTS/extraer-ficha.st"
  cp "$PASOS/FichasService-2.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  cp "$PASOS/FichasController-2.java" "$PROYECTO/$ASISTENTE/FichasController.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha entity 01-webcam.txt "$env_modelo; FichasService con entity(FichaProducto.class)" jq
  parar
  registro_app entity-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  completo=$(anterior 0)
  siguiente entity-esquema
  {
    echo "Recorte de $(basename "$completo"): la línea de la petición de"
    echo "SimpleLoggerAdvisor, con el contexto que lleva el formato y el esquema"
    echo "JSON que BeanOutputConverter añade al mensaje del usuario."
    echo
    awk '
      /SimpleLoggerAdvisor +: request: / { dentro = 1 }
      dentro { print; if (/context=/) visto = 1; if (visto && /\}\]$/) exit }
    ' "$completo"
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  cp "$PASOS/FichasService-3.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha response-entity 01-webcam.txt "$env_modelo; FichasService con responseEntity(FichaProducto.class)" jq
  ficha response-entity-altavoz 05-altavoz.txt "$env_modelo; el mismo" jq
  parar
  registro_app response-entity-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  grep_registro response-entity-uso "las líneas de FichasService" 'FichasService +:'
  mkdir -p "$PROYECTO/$PRUEBAS"
  cp "$PASOS/ModeloFalso.java" "$PROYECTO/$PRUEBAS/ModeloFalso.java"
  cp "$PASOS/Cap04Test-1.java" "$PROYECTO/$PRUEBAS/Cap04Test.java"
  PASO_MODELO="sin modelo (ModeloFalso): ./mvnw verify sin OPENROUTER_API_KEY ni MODELO_CHAT" \
    paso verify-1 "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT ni PROVEEDOR_URL)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u PROVEEDOR_URL ./mvnw verify
  corte() {  # corte <fichero>: Surefire, el resultado de Maven y lo que imprime MockMvc
    grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? )|^ +(Status|Body|Type) = |^Resolved Exception:|StructuredOutputValidationAdvisor +: JSON validation failed' "$1" | cut -c1-240 || true
  }
  completo=$(anterior 0)
  siguiente verify-1-recortada
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, el resultado de"
    echo "Maven, las de la respuesta que imprime MockMvc (Status, Body y la excepción"
    echo "resuelta) y los avisos de StructuredOutputValidationAdvisor, cortadas a 240"
    echo "caracteres."
    echo; corte "$completo"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "La salida estructurada del proveedor"
  cp "$PASOS/FichasService-proveedor.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  local antes_lote
  antes_lote=$(($(lineas_registro) + 1))
  diez proveedor "$env_modelo; FichasService con useProviderStructuredOutput() (pasos/FichasService-proveedor.java)" \
    "salida estructurada del proveedor con el esquema de FichaProducto, sin null"
  parar
  siguiente proveedor-cuerpo
  {
    echo "Recorte de registro.jsonl: el response_format del cuerpo de la primera"
    echo "petición del lote anterior (01-webcam.txt), como lo envió catalogo; y los"
    echo "mensajes, para ver que el esquema ya no va en el del usuario."
    echo "Orden: sed -n ${antes_lote}p salidas/registro.jsonl | jq '.peticion | {messages, response_format}'"
    echo
    sed -n "${antes_lote}p" "$SALIDAS/registro.jsonl" | jq '.peticion | {messages, response_format}'
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  # El máximo corto, a mano en el texto; aquí con sed sobre FichasService-3.java.
  sed 's/\.maxTokens(4000)/.maxTokens(300)/' "$PASOS/FichasService-3.java" \
    > "$PROYECTO/$ASISTENTE/FichasService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha corto 01-webcam.txt "$env_modelo; FichasService con .maxTokens(300) en lugar de .maxTokens(4000)" jq
  parar
  cp "$PASOS/FichasService-3.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  echo

  echo "Validar en el borde"
  cp "$PASOS/FichasService-4.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha validar-altavoz 05-altavoz.txt "$env_modelo; FichasService con validateSchema() (pasos/FichasService-4.java) y FichaProducto sin null en el esquema" jq
  parar
  registro_app validar-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  grep_registro validar-avisos "las líneas de StructuredOutputValidationAdvisor y de FichasService" \
    'StructuredOutputValidationAdvisor +:|FichasService +:'
  # De dónde llega @Schema, en el orden del texto (añadido el 2026-12-24).
  # Va como 19a para no renumerar las salidas siguientes, que el texto ya cita; no llama a ningún modelo.
  fichero=$SALIDAS/19a-swagger-arbol.txt
  set +e
  (cd "$PROYECTO" && ./mvnw -q dependency:tree -Dincludes=io.swagger.core.v3 \
      -DoutputFile=arbol.txt && cat arbol.txt) > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  rm -f "$PROYECTO/arbol.txt"
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: ./mvnw -q dependency:tree -Dincludes=io.swagger.core.v3 -DoutputFile=arbol.txt; cat arbol.txt; rm arbol.txt"
    echo "Código de salida: $codigo"
    echo; recorta < "$tmp/salida"; } > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  [[ "$codigo" == 0 ]] || { echo "dependency:tree falló: mira $fichero" >&2; return 1; }
  cp "$PASOS/pom.xml" "$PROYECTO/pom.xml"
  cp "$PASOS/FichaProducto.java" "$PASOS/FichasService.java" "$PASOS/FichasController.java" \
    "$PROYECTO/$ASISTENTE/"
  # spring-boot:run compila también las pruebas: Cap04Test llega con el
  # constructor nuevo de FichasService.
  cp "$PASOS/Cap04Test.java" "$PROYECTO/$PRUEBAS/Cap04Test.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha nulos-altavoz 05-altavoz.txt "$env_modelo; FichaProducto con @Schema(nullable = true) y Bean Validation; FichasService con StructuredOutputValidationAdvisor (maxRepeatAttempts 2) y Validator" jq
  parar
  registro_app nulos-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  completo=$(anterior 0)
  siguiente nulos-esquema
  {
    echo "Recorte de $(basename "$completo"): el esquema JSON que escribe"
    echo "StructuredOutputValidationAdvisor al construirse (DEBUG), y sus líneas y"
    echo "las de FichasService durante la petición."
    echo
    awk '/StructuredOutputValidationAdvisor +: Generated JSON Schema:/ { dentro = 1 }
      dentro { print; if (/^\}$/) exit }' "$completo"
    echo
    grep -E 'StructuredOutputValidationAdvisor +: (JSON|Validating)|FichasService +:' "$completo" || true
  } | recorta > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  PASO_MODELO="sin modelo (ModeloFalso): ./mvnw verify sin OPENROUTER_API_KEY ni MODELO_CHAT" \
    paso verify "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT ni PROVEEDOR_URL)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u PROVEEDOR_URL ./mvnw verify
  completo=$(anterior 0)
  siguiente verify-recortada
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, el resultado de"
    echo "Maven, las de la respuesta que imprime MockMvc (Status, Body y la excepción"
    echo "resuelta) y los avisos de StructuredOutputValidationAdvisor, cortadas a 240"
    echo "caracteres."
    echo; corte "$completo"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  PASO_MODELO=registro paso verify-modelo \
    "./mvnw verify -Dgroups=modelo ($env_modelo)" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" ./mvnw verify -Dgroups=modelo
  completo=$(anterior 0)
  siguiente verify-modelo-recortada
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, el resultado de"
    echo "Maven y las de FichasService y StructuredOutputValidationAdvisor."
    echo; corte "$completo"; grep -E 'FichasService +:' "$completo" | cut -c1-240 || true; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Lo que el correo no dice"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  diez fichas "$env_modelo; el catalogo del capítulo (esquema en el prompt, con null)" \
    "esquema en el prompt con null, StructuredOutputValidationAdvisor (maxRepeatAttempts 2) y Bean Validation"
  parar
  registro_app fichas-registro "./mvnw spring-boot:run (parado al terminar el lote anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  grep_registro fichas-avisos "los avisos de StructuredOutputValidationAdvisor y las líneas de FichasService" \
    'StructuredOutputValidationAdvisor +: JSON validation failed|FichasService +:'
  cp "$PASOS/FichasService-proveedor-nulos.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  diez proveedor-nulos "$env_modelo; FichasService con useProviderStructuredOutput() (pasos/FichasService-proveedor-nulos.java) y FichaProducto con null" \
    "salida estructurada del proveedor con el esquema de FichaProducto con null, StructuredOutputValidationAdvisor y Bean Validation"
  parar
  cp "$PASOS/FichasService.java" "$PROYECTO/$ASISTENTE/FichasService.java"
  echo

  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  local uso_despues
  uso_despues=$(uso_clave)
  if [[ "$uso_antes" == "$uso_despues" ]]; then
    echo "Uso de la clave: el mismo antes y después ($uso_despues $): coste 0 €."
  else
    echo "Uso de la clave: $uso_antes $ antes y $uso_despues $ después: ha cambiado."
  fi
  echo "Peticiones que vio registro.py: $(lineas_registro)"
  echo "Pruebas por defecto: $(grep -h -E '^\[INFO\] Tests run:' "$SALIDAS"/*-verify.txt | tail -1 | sed 's/^\[INFO\] //')"
  echo "Pruebas con -Dgroups=modelo: $(grep -h -E '^\[INFO\] Tests run:' "$SALIDAS"/*-verify-modelo.txt | tail -1 | sed 's/^\[INFO\] //')"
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
