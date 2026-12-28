#!/usr/bin/env bash
# ejemplos/cap03/ejecutar.sh — los pasos del capítulo 3 en el orden del
# texto: del ChatModel al ChatClient con AsistenteService, los prompts en
# prompts/, las opciones por petición, SimpleLoggerAdvisor y las pruebas
# con ModeloFalso.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, red y la clave de la API en OPENROUTER_API_KEY. La clave no
# se escribe en ningún fichero: al terminar, el guion la busca en salidas/
# y, si estuviera, las borra todas.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap03 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap02/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 2, no el árbol de trabajo. Sobre esa copia aplica los pasos
# con las órdenes del texto (./mvnw spring-boot:run, curl, ./mvnw verify) y
# con los ficheros de pasos/, en este orden: AsistenteService-1.java y
# PreguntaController-1.java (el ChatClient con el mensaje de sistema en
# línea); sistema.st, describir-producto.st, AsistenteService-2.java y
# PreguntaController-2.java (los prompts en prompts/ y la descripción); las
# tres plantillas de los errores provocados (sin-valor, llaves, escapadas);
# Descripcion.java, AsistenteService-3.java, PreguntaController-3.java y
# application-opciones.properties (ChatOptions y chatResponse()), con
# AsistenteService-semilla.java (OpenAiChatOptions) y un maxTokens corto
# como pasos que se deshacen; AsistenteService-4.java y application.properties
# (SimpleLoggerAdvisor y su nivel de registro); pom.xml, ModeloFalso.java y
# Cap03Test.java (las pruebas). No lee ni escribe ejemplos/cap03/catalogo.
# Al final compara OBRA/catalogo con ejemplos/cap03/catalogo del commit REF,
# sacado con git archive, y lo guarda en salidas/final-diff.txt; con el
# argumento comparar, solo hace esa comparación sobre el OBRA de una
# ejecución anterior. Maven no rehace ningún bloqueo de dependencias: las
# versiones salen del pom.xml y de los BOM de Spring Boot 4.2.1 y Spring AI
# 2.1.1.
#
# catalogo arranca en el puerto PUERTO (por defecto 8080, por SERVER_PORT)
# y el guion se para si está ocupado. Las llamadas al modelo pasan por
# registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y guarda cada petición y su respuesta, sin la cabecera
# Authorization, en salidas/registro.jsonl; de ahí salen las cabeceras de
# las salidas del modelo. Hace once peticiones al modelo del libro: diez
# desde catalogo y una desde la prueba con @Tag("modelo"). Los dos errores
# de la plantilla fallan antes de llamar al modelo.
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
OBRA=${OBRA:-$REPO/.prueba/cap03}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/catalogo
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
PROMPTS=src/main/resources/prompts

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap03|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/catalogo frente a ejemplos/cap03/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap03/catalogo" 2>/dev/null; then
    echo "ejemplos/cap03/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap03/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap03/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap03/catalogo de $REF> …/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap03/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap03/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap03/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap03/catalogo de $REF: hay diferencias" \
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
if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap02/catalogo/pom.xml" 2>/dev/null; then
  echo "No encuentro ejemplos/cap02/catalogo en $REF." >&2
  exit 1
fi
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
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista.json" | head -1)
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
# registro.jsonl, con el modelo, las opciones y los mensajes del cuerpo.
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
      "  Mensajes del cuerpo (sin el salto de línea final, con sangría):",
      (.peticion.messages[] | "    \(.role): \(.content | sub("\n+$"; "") | gsub("\n"; "\n      "))")
     else empty end),
    ((.respuesta | fromjson?) as $r |
      if $r.choices then
        "  finish_reason: \($r.choices[0].finish_reason); tokens: \($r.usage.prompt_tokens) de entrada, \($r.usage.completion_tokens) de salida (\($r.usage.completion_tokens_details.reasoning_tokens // 0) de razonamiento); coste: \($r.usage.cost)"
      elif $r.error then "  Error: \($r.error.message)"
      else empty end)'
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
    ./mvnw spring-boot:run ${ARGUMENTOS:+-Dspring-boot.run.arguments=$ARGUMENTOS}) \
    > "$log" 2>&1 &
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

# pila <fichero de entrada>: las líneas de nivel ERROR del registro y la
# primera excepción, con la pila de llamadas cortada tras la primera línea
# de com.ejemplo.catalogo.
pila() {
  awk '
    / ERROR [0-9]+ --- / && !vista { print; errores = 1; next }
    /^[a-z][A-Za-z0-9_.$]*(Exception|Error)(:|$)/ && !vista { if (errores) print ""; dentro = 1; vista = 1 }
    dentro && /^\tat / { print; if ($0 ~ /com\.ejemplo\.catalogo/) { print "\t…"; dentro = 0 }; next }
    dentro { print }
  ' "$1"
}

# llamada <nombre> <ruta> <orden en texto> <cómo está arrancado catalogo>
# [jq]: la petición del texto con curl contra catalogo; la cabecera lleva
# lo que vio registro.py, si la petición pasó por él. Con jq, el cuerpo de
# la respuesta pasa por jq, como en la orden del texto.
llamada() {
  local nombre=$1 ruta=$2 orden=$3 entorno=$4 formato=${5:-} fichero http seg antes medida
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/respuesta"
  medida=$(curl -s -g "localhost:$PUERTO$ruta" --max-time 600 \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(awk -v x="${medida#* }" 'BEGIN { printf "%.1f", x }' | tr . ,)
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo "catalogo: $entorno"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    if [[ "$(lineas_registro)" -ge "$antes" ]]; then visto "$antes"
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

# pregunta <nombre> <texto> <entorno>: GET /asistente/pregunta, como en el 2.
pregunta() {
  local q
  q=$(jq -rn --arg t "$2" '$t | @uri')
  llamada "$1" "/asistente/pregunta?texto=$q" \
    "curl -s -G localhost:$PUERTO/asistente/pregunta --data-urlencode 'texto=$2'" "$3"
}

# descripcion <nombre> <entorno> [jq]: GET /asistente/productos/1/descripcion.
descripcion() {
  local orden="curl -s localhost:$PUERTO/asistente/productos/1/descripcion"
  [[ "${3:-}" == jq ]] && orden="$orden | jq"
  llamada "$1" /asistente/productos/1/descripcion "$orden" "$2" "${3:-}"
}

guardar_pila() {  # guardar_pila: recorte del registro del paso anterior
  local de
  de=$(basename "$(anterior 0)")
  siguiente "$1"
  { echo "Recorte de $de: las líneas de nivel ERROR y la excepción, con su pila"
    echo "de llamadas hasta catalogo."
    echo; pila "$log" | recorta; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
}

principal() {
  set -e
  trap parar_procesos EXIT
  echo "Pasos del capítulo 3 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | head -1); $(curl --version | head -1 | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "catalogo de partida: ejemplos/cap02/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo
  local uso_antes registro_puerto via env_modelo fichero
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

  echo "El catalogo del capítulo 2"
  git -C "$REPO" archive "$REF" ejemplos/cap02/catalogo | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap02/catalogo" "$OBRA/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap02/catalogo, copiado a catalogo/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find catalogo -type f | sort):"
    (cd "$OBRA" && find catalogo -type f | sort)
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Del ChatModel al ChatClient"
  cp "$PASOS/AsistenteService-1.java" "$PROYECTO/$ASISTENTE/AsistenteService.java"
  cp "$PASOS/PreguntaController-1.java" "$PROYECTO/$ASISTENTE/PreguntaController.java"
  ARGUMENTOS=--debug arrancar "-PROVEEDOR_URL" "MODELO_CHAT=$MODELO" || true
  parar
  registro_app debug "./mvnw spring-boot:run -Dspring-boot.run.arguments=--debug (parado en cuanto arranca)" \
    "OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; SERVER_PORT=$PUERTO"
  local completo
  completo=$(anterior 0)
  siguiente debug-chatclient
  {
    echo "Recorte de $(basename "$completo"): de las coincidencias positivas del informe"
    echo "de condiciones, los dos bloques de ChatClientAutoConfiguration que crean el"
    echo "ChatClient.Builder (la clase y su método chatClientBuilder)."
    echo
    awk '
      /^Positive matches:/ { print; print "-----------------"; print ""; seccion = 1; next }
      /^Negative matches:/ { seccion = 0 }
      seccion && /^   [A-Za-z]/ { bloque = ($0 ~ /^   ChatClientAutoConfiguration(#chatClientBuilder)? matched:/) }
      seccion && bloque { print }
    ' "$completo"
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  pregunta precio-teclado "¿Cuánto cuesta el teclado mecánico?" "$env_modelo"
  parar
  echo

  echo "Los prompts fuera del código"
  mkdir -p "$PROYECTO/$PROMPTS"
  cp "$PASOS/sistema.st" "$PASOS/describir-producto.st" "$PROYECTO/$PROMPTS/"
  cp "$PASOS/AsistenteService-2.java" "$PROYECTO/$ASISTENTE/AsistenteService.java"
  cp "$PASOS/PreguntaController-2.java" "$PROYECTO/$ASISTENTE/PreguntaController.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion descripcion "$env_modelo"
  parar
  # Errores provocados: la plantilla cambia y catalogo se vuelve a arrancar,
  # porque spring-boot:run la lee de target/classes.
  cp "$PASOS/describir-producto-sin-valor.st" "$PROYECTO/$PROMPTS/describir-producto.st"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion sin-valor "$env_modelo; prompts/describir-producto.st con {peso} (pasos/describir-producto-sin-valor.st)"
  parar
  registro_app sin-valor-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  guardar_pila sin-valor-pila
  cp "$PASOS/describir-producto-llaves.st" "$PROYECTO/$PROMPTS/describir-producto.st"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion llaves "$env_modelo; prompts/describir-producto.st con llaves literales (pasos/describir-producto-llaves.st)"
  parar
  registro_app llaves-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  guardar_pila llaves-pila
  cp "$PASOS/describir-producto-escapadas.st" "$PROYECTO/$PROMPTS/describir-producto.st"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion escapadas "$env_modelo; prompts/describir-producto.st con las llaves escapadas (pasos/describir-producto-escapadas.st)"
  parar
  cp "$PASOS/describir-producto.st" "$PROYECTO/$PROMPTS/describir-producto.st"
  echo

  echo "Opciones por petición"
  cp "$PASOS/Descripcion.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/AsistenteService-3.java" "$PROYECTO/$ASISTENTE/AsistenteService.java"
  cp "$PASOS/PreguntaController-3.java" "$PROYECTO/$ASISTENTE/PreguntaController.java"
  cp "$PASOS/application-opciones.properties" "$PROYECTO/src/main/resources/application.properties"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion opciones "$env_modelo" jq
  parar
  ARGUMENTOS=--spring.ai.openai.chat.max-tokens=50 arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  local con_args="$env_modelo; ./mvnw spring-boot:run -Dspring-boot.run.arguments=--spring.ai.openai.chat.max-tokens=50"
  descripcion cual-manda "$con_args" jq
  pregunta cual-manda-pregunta "¿Qué es un teclado mecánico? Responde en una frase." "$con_args"
  parar
  cp "$PASOS/AsistenteService-semilla.java" "$PROYECTO/$ASISTENTE/AsistenteService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion semilla "$env_modelo; AsistenteService con OpenAiChatOptions y seed(7) (pasos/AsistenteService-semilla.java)" jq
  parar
  # El máximo corto, a mano en el texto; aquí con sed sobre AsistenteService-3.java.
  sed 's/\.maxTokens(2000)/.maxTokens(100)/' "$PASOS/AsistenteService-3.java" \
    > "$PROYECTO/$ASISTENTE/AsistenteService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion corto "$env_modelo; AsistenteService con .maxTokens(100) en lugar de .maxTokens(2000)" jq
  parar
  cp "$PASOS/AsistenteService-3.java" "$PROYECTO/$ASISTENTE/AsistenteService.java"
  echo

  echo "Advisors: ver lo que sale y lo que vuelve"
  cp "$PASOS/AsistenteService-4.java" "$PROYECTO/$ASISTENTE/AsistenteService.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion sin-nivel "$env_modelo; SimpleLoggerAdvisor en AsistenteService, sin logging.level en application.properties" jq
  parar
  siguiente sin-nivel-registro
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: grep -c SimpleLoggerAdvisor <registro de catalogo del paso anterior>"
    echo "Entorno: $env_modelo; SERVER_PORT=$PUERTO"
    echo
    grep -c SimpleLoggerAdvisor "$log" || true
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  cp "$PASOS/application.properties" "$PROYECTO/src/main/resources/application.properties"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  descripcion con-nivel "$env_modelo; con logging.level.org.springframework.ai.chat.client.advisor=DEBUG" jq
  parar
  registro_app con-nivel-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  completo=$(anterior 0)
  siguiente con-nivel-recorte
  {
    echo "Recorte de $(basename "$completo"): las dos líneas de SimpleLoggerAdvisor."
    echo "De la respuesta, hasta \"results\" (la lista que repite \"result\"), con el"
    echo "texto del razonamiento (reasoningContent y las partes \"reasoning\") cortado a"
    echo "60 caracteres con «…»."
    echo "OPENROUTER_API_KEY buscada en el registro completo:" \
      "$(grep -cF -- "$OPENROUTER_API_KEY" "$log" || true) apariciones."
    echo "Cabecera Authorization buscada en el registro completo:" \
      "$(grep -ci 'authorization' "$log" || true) apariciones."
    echo
    awk '
      function corta() {  # el valor de la línea, a 60 caracteres
        i = index($0, ": \""); fin = ($0 ~ /",$/) ? "\"," : "\""
        if (length($0) > i + 63) print substr($0, 1, i + 63) "…" fin; else print
      }
      /SimpleLoggerAdvisor +: request: / { print; peticion = !/context=\{.*\}\]$/; next }
      peticion { print; if (/context=\{.*\}\]$/) peticion = 0; next }
      /SimpleLoggerAdvisor +: response: / { print; dentro = 1; next }
      dentro && /^  "results" : / { print "  …"; print "}"; dentro = 0; next }
      dentro && /"reasoningContent" : / { corta(); next }
      dentro && /"type" : "reasoning",/ { print; razonamiento = 1; next }
      dentro && razonamiento && /"text" : / { corta(); razonamiento = 0; next }
      dentro { print }
    ' "$log" | recorta
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Probar sin el modelo"
  mkdir -p "$PROYECTO/$PRUEBAS"
  cp "$PASOS/pom.xml" "$PROYECTO/pom.xml"
  cp "$PASOS/ModeloFalso.java" "$PASOS/Cap03Test.java" "$PROYECTO/$PRUEBAS/"
  PASO_MODELO="sin modelo (ModeloFalso): ./mvnw verify sin OPENROUTER_API_KEY ni MODELO_CHAT" \
    paso verify "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT ni PROVEEDOR_URL)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u PROVEEDOR_URL ./mvnw verify
  corte() {  # corte <fichero>: las líneas de Maven de las pruebas y el resultado
    grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? )' "$1" | cut -c1-200 || true
  }
  completo=$(anterior 0)
  siguiente verify-recortada
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire y el resultado de Maven."
    echo; corte "$completo"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  PASO_MODELO=registro paso verify-modelo \
    "./mvnw verify -Dgroups=modelo ($env_modelo)" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" ./mvnw verify -Dgroups=modelo
  completo=$(anterior 0)
  siguiente verify-modelo-recortada
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire y el resultado de Maven."
    echo; corte "$completo"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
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
