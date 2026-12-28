#!/usr/bin/env bash
# ejemplos/cap02/ejecutar.sh — los pasos del capítulo 2 en el orden del
# texto: catalogo copiado de Docker y Kubernetes, subido a Spring Boot 4.2.1,
# con el starter de Spring AI, sus tres propiedades y PreguntaController.
#
# Necesita Java 25 (Temurin 25.0.5.1+2), git, curl, jq, unzip, python3, red,
# la clave de la API en OPENROUTER_API_KEY y el repositorio de Docker y
# Kubernetes para desarrolladores en DK, una carpeta con un clon (no tiene
# valor por defecto). La clave no se escribe en ningún fichero: al terminar,
# el guion la busca en salidas/ y, si estuviera, las borra todas.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap02 del repositorio,
# que se borra y se crea de nuevo) desde catalogo tal como lo dejó Docker y
# Kubernetes, en Spring Boot 4.1.1: ejemplos/catalogo de ese repositorio en
# el commit DK_COMMIT (por defecto HEAD). Esos
# mismos ficheros, sin nada más, están en partida/catalogo para el lector que
# no tiene aquel libro (comparados con diff -r el 2026-12-24: idénticos); el
# guion los sigue sacando de DK para que la copia no se lea de sí misma. El
# capítulo 1 no deja ningún proyecto. Sobre esa copia aplica los pasos con
# las órdenes del texto (./mvnw wrapper:wrapper, ./mvnw verify, ./mvnw
# spring-boot:run, curl) y con los ficheros de pasos/: pom-1.xml es el
# pom.xml en 4.2.1 sin las versiones fijadas de Tomcat y Jackson; pom-2.xml,
# con spring-ai-bom y el starter; application.properties y
# PreguntaController.java, los del capítulo. No lee ni escribe ejemplos/
# catalogo. Al final compara OBRA/catalogo con ejemplos/cap02/catalogo del
# commit REF (por defecto HEAD), sacado con git archive, no con el árbol de
# trabajo, y lo guarda en salidas/final-diff.txt; con el argumento comparar,
# solo hace esa comparación sobre el OBRA de una ejecución anterior. Maven
# no rehace ningún bloqueo de dependencias: las versiones salen del
# pom.xml y de los BOM de Spring Boot 4.2.1 y Spring AI 2.1.1.
#
# catalogo arranca en el puerto PUERTO (por defecto 8080, por SERVER_PORT)
# y el guion se para si está ocupado. Las llamadas al modelo pasan por
# registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y guarda cada petición y su respuesta, sin la cabecera
# Authorization, en salidas/registro.jsonl; de ahí salen las cabeceras de
# las salidas del modelo. Los errores provocados (sin clave, sin /v1) van
# directos a OpenRouter. Hace tres peticiones a un modelo gratuito y dos
# que fallan antes de llegar a un modelo (401 y 404); la del modelo por
# defecto, sin spring.ai.openai.chat.model, la corta registro.py sin
# enviarla (es de pago).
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
OBRA=${OBRA:-$REPO/.prueba/cap02}
DK=${DK:-}
DK_COMMIT=${DK_COMMIT:-HEAD}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/catalogo
COPIA=(src pom.xml mvnw mvnw.cmd .mvn .gitignore .gitattributes .dockerignore
  Dockerfile compose.yaml)

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap02|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/catalogo frente a ejemplos/cap02/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap02/catalogo" 2>/dev/null; then
    echo "ejemplos/cap02/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap02/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap02/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap02/catalogo de $REF> …/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap02/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap02/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap02/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap02/catalogo de $REF: hay diferencias" \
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
for programa in git curl jq unzip python3 java lsof; do
  command -v "$programa" >/dev/null || { echo "Falta $programa." >&2; exit 1; }
done
if ! java -version 2>&1 | grep -q '"25\.0\.5\.1"'; then
  echo "Este guion se escribió con Java 25.0.5.1 y hay otro:" >&2
  java -version 2>&1 | head -1 >&2
  exit 1
fi
if [[ -z "$DK" ]] || ! git -C "$DK" cat-file -e "$DK_COMMIT:ejemplos/catalogo/pom.xml" 2>/dev/null; then
  echo "No encuentro catalogo de Docker y Kubernetes en DK='$DK' ($DK_COMMIT)." >&2
  echo "Indica dónde está ese repositorio con DK=…" >&2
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

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/catalogo y
# guarda su salida (también la de error) con la cabecera y el código.
paso() {
  local nombre=$1 orden=$2 fichero codigo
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

# pila <fichero de entrada>: la primera excepción del registro, con la pila
# de llamadas cortada tras la primera línea de com.ejemplo.catalogo.
pila() {
  awk '
    /^[a-z][A-Za-z0-9_.$]*(Exception|Error)[:]/ && !vista { dentro = 1; vista = 1 }
    dentro && /^\tat / { print; if ($0 ~ /com\.ejemplo\.catalogo/) { print "\t…"; dentro = 0 }; next }
    dentro { print }
  ' "$1"
}

# pregunta <nombre> <texto> <cómo está arrancado catalogo>: la orden del
# texto con curl contra /asistente/pregunta; la cabecera lleva lo que vio
# registro.py, si la petición pasó por él.
pregunta() {
  local nombre=$1 texto=$2 entorno=$3 fichero http seg antes
  siguiente "$nombre"
  antes=$(wc -l < "$SALIDAS/registro.jsonl" | tr -d ' ')
  local medida
  rm -f "$tmp/respuesta"
  medida=$(curl -s -G "localhost:$PUERTO/asistente/pregunta" \
    --data-urlencode "texto=$texto" --max-time 600 \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(awk -v x="${medida#* }" 'BEGIN { printf "%.1f", x }' | tr . ,)
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s -G localhost:$PUERTO/asistente/pregunta --data-urlencode 'texto=$texto'"
    echo "catalogo: $entorno"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    tail -n +"$((antes + 1))" "$SALIDAS/registro.jsonl" |
      jq -r --slurpfile l "$tmp/lista.json" '
      "Petición que vio registro.py: \(.metodo) \(.ruta), HTTP \(.codigo), en \((.ms / 100 | round) / 10 | tostring | sub("\\."; ",")) s",
      (if .peticion then
        .peticion.model as $m |
        "  Modelo pedido: \($m)",
        "  Identificador fechado: \(([$l[0].data[] | select(.id == $m) | .canonical_slug] | first) // "no está en /api/v1/models")",
        "  Campos del cuerpo: \(.peticion | keys | join(", "))"
       else empty end),
      ((.respuesta | fromjson?) as $r |
        if $r.choices then
          "  finish_reason: \($r.choices[0].finish_reason); tokens: \($r.usage.prompt_tokens) de entrada, \($r.usage.completion_tokens) de salida (\($r.usage.completion_tokens_details.reasoning_tokens // 0) de razonamiento); coste: \($r.usage.cost)"
        elif $r.error then "  Error: \($r.error.message)"
        else empty end)'
    echo
    if [[ -f "$tmp/respuesta" ]]; then cat "$tmp/respuesta"; echo; fi
  } > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (cat "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

principal() {
  set -e
  trap parar_procesos EXIT
  echo "Pasos del capítulo 2 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | head -1); $(curl --version | head -1 | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "catalogo, de Docker y Kubernetes: $DK_COMMIT"
  echo
  local uso_antes registro_puerto env_modelo
  uso_antes=$(uso_clave)

  echo "catalogo en Spring Boot 4.2"
  git -C "$DK" archive "$DK_COMMIT" ejemplos/catalogo | tar -x -C "$tmp"
  mkdir -p "$PROYECTO"
  (cd "$tmp/ejemplos/catalogo" && cp -R "${COPIA[@]}" "$PROYECTO/")
  local fichero
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: cp -R ${COPIA[*]} <catalogo de Docker y Kubernetes> catalogo/"
    echo "Copiado (find catalogo -type f | sort):"
    (cd "$OBRA" && find catalogo -type f | sort)
    echo
    echo "No copiado (lo que hay en la carpeta de Docker y Kubernetes y no en catalogo/):"
    (cd "$tmp/ejemplos/catalogo" && for f in * .[!.]*; do
       [[ " ${COPIA[*]} " == *" $f "* ]] || echo "$f"; done)
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  paso maven-antes "./mvnw -v" ./mvnw -v
  paso wrapper "./mvnw wrapper:wrapper -Dmaven=3.10.3" ./mvnw wrapper:wrapper -Dmaven=3.10.3
  paso maven-despues "./mvnw -v" ./mvnw -v
  # El parent a 4.2.1, a mano en el texto; aquí con sed, y con las versiones
  # fijadas de Docker y Kubernetes todavía puestas.
  sed -i.bak 's#<version>4.1.1</version>#<version>4.2.1</version>#' "$PROYECTO/pom.xml"
  rm -f "$PROYECTO/pom.xml.bak"
  local evaluar="./mvnw -q help:evaluate -Dexpression=tomcat.version -DforceStdout; echo; ./mvnw -q help:evaluate -Dexpression=jackson-bom.version -DforceStdout; echo"
  paso versiones-fijadas "$evaluar (parent 4.2.1, con tomcat.version y jackson-bom.version fijadas)" \
    bash -c "$evaluar"
  cp "$PASOS/pom-1.xml" "$PROYECTO/pom.xml"
  paso versiones-de-4.2.1 "$evaluar (sin las dos propiedades: pasos/pom-1.xml)" \
    bash -c "$evaluar"
  paso verify-4.2.1 "./mvnw verify" ./mvnw verify
  arrancar "-OPENROUTER_API_KEY" "-MODELO_CHAT" "-PROVEEDOR_URL" || true
  paso productos "curl -s localhost:$PUERTO/productos | jq" \
    bash -c "curl -s localhost:$PUERTO/productos | jq"
  parar
  registro_app arranque-4.2.1 "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "sin OPENROUTER_API_KEY, MODELO_CHAT ni PROVEEDOR_URL; SERVER_PORT=$PUERTO"
  echo

  echo "El starter y sus propiedades"
  cp "$PASOS/pom-2.xml" "$PROYECTO/pom.xml"
  paso verify-con-starter "./mvnw verify (pom-2.xml, sin propiedades de Spring AI ni OPENROUTER_API_KEY)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u PROVEEDOR_URL ./mvnw verify
  siguiente verify-con-starter-recortada
  {
    echo "Recorte de $(printf '%02d' $((n - 1)))-verify-con-starter.txt: la causa del fallo"
    echo "(la primera línea Caused by: java.lang.IllegalStateException) y el resumen de Maven."
    echo
    grep -m1 'Caused by: java.lang.IllegalStateException' "$SALIDAS/$(printf '%02d' $((n - 1)))-verify-con-starter.txt" || true
    echo
    grep -E '^\[(ERROR|INFO)\] (Tests run|BUILD|  CatalogoApplicationTests)' \
      "$SALIDAS/$(printf '%02d' $((n - 1)))-verify-con-starter.txt" | cut -c1-200 || true
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  local jar="$HOME/.m2/repository/org/springframework/ai/spring-ai-autoconfigure-model-openai/2.1.1/spring-ai-autoconfigure-model-openai-2.1.1.jar"
  local filtro='.properties[] | select(.name | test("^spring\\.ai\\.openai\\.(base-url|api-key|chat\\.model|chat\\.options\\.model)$"))'
  paso metadatos "unzip -p ~/.m2/repository/org/springframework/ai/spring-ai-autoconfigure-model-openai/2.1.1/spring-ai-autoconfigure-model-openai-2.1.1.jar META-INF/spring-configuration-metadata.json | jq '$filtro'" \
    bash -c "unzip -p '$jar' META-INF/spring-configuration-metadata.json | jq '$filtro'"
  cp "$PASOS/application.properties" "$PROYECTO/src/main/resources/application.properties"
  paso verify-con-propiedades "./mvnw verify (con las tres propiedades, sin OPENROUTER_API_KEY ni MODELO_CHAT)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u PROVEEDOR_URL ./mvnw verify
  echo

  echo "La primera llamada"
  # Las llamadas al modelo pasan por registro.py (cabecera del guion).
  registro_puerto=$((18000 + RANDOM % 900 + 100))
  : > "$SALIDAS/registro.jsonl"
  set -m
  python3 "$CARPETA/registro.py" "$registro_puerto" "$SALIDAS/registro.jsonl" \
    > /dev/null 2>&1 &
  registro=$!
  set +m
  sleep 1
  local via="http://127.0.0.1:$registro_puerto/api/v1"
  mkdir -p "$PROYECTO/src/main/java/com/ejemplo/catalogo/asistente"
  cp "$PASOS/PreguntaController.java" "$PROYECTO/src/main/java/com/ejemplo/catalogo/asistente/"
  env_modelo="OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; PROVEEDOR_URL=$via (registro.py, que reenvía a https://openrouter.ai/api/v1)"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  pregunta primera "¿Qué es un teclado mecánico? Responde en una frase." "$env_modelo"
  parar
  registro_app arranque "./mvnw spring-boot:run (parado al terminar el paso anterior)" "$env_modelo; SERVER_PORT=$PUERTO"
  # Lo que pide catalogo sin spring.ai.openai.chat.model: registro.py lo
  # corta sin enviarlo, porque el modelo por defecto es de pago. Es una
  # comprobación: el lector, sin registro.py, mandaría esa petición.
  grep -v '^spring\.ai\.openai\.chat\.model=' "$PASOS/application.properties" \
    > "$PROYECTO/src/main/resources/application.properties"
  arrancar "PROVEEDOR_URL=$via" "-MODELO_CHAT" || true
  pregunta sin-chat-model "¿Qué es un teclado mecánico? Responde en una frase." \
    "sin la línea spring.ai.openai.chat.model en application.properties; PROVEEDOR_URL=$via (registro.py, que corta lo que no acaba en :free sin enviarlo)"
  parar
  registro_app sin-chat-model-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "sin la línea spring.ai.openai.chat.model; OPENROUTER_API_KEY; PROVEEDOR_URL=$via; SERVER_PORT=$PUERTO"
  cp "$PASOS/application.properties" "$PROYECTO/src/main/resources/application.properties"
  arrancar "-OPENROUTER_API_KEY" "-PROVEEDOR_URL" "MODELO_CHAT=$MODELO" || true
  pregunta sin-clave "¿Qué es un teclado mecánico? Responde en una frase." \
    "sin OPENROUTER_API_KEY; MODELO_CHAT=$MODELO; PROVEEDOR_URL sin definir (https://openrouter.ai/api/v1)"
  parar
  registro_app sin-clave-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "sin OPENROUTER_API_KEY; MODELO_CHAT=$MODELO; SERVER_PORT=$PUERTO"
  siguiente sin-clave-pila
  { echo "Recorte de $(printf '%02d' $((n - 1)))-sin-clave-registro.txt: la excepción y su pila de llamadas hasta catalogo."
    echo; pila "$log" | recorta; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  arrancar "PROVEEDOR_URL=https://openrouter.ai/api" "MODELO_CHAT=$MODELO" || true
  pregunta sin-v1 "¿Qué es un teclado mecánico? Responde en una frase." \
    "OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; PROVEEDOR_URL=https://openrouter.ai/api (sin /v1)"
  parar
  registro_app sin-v1-registro "PROVEEDOR_URL=https://openrouter.ai/api ./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; SERVER_PORT=$PUERTO"
  siguiente sin-v1-pila
  { echo "Recorte de $(printf '%02d' $((n - 1)))-sin-v1-registro.txt: la excepción y su pila de llamadas hasta catalogo."
    echo; pila "$log" | recorta; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Lo que se ha autoconfigurado"
  ARGUMENTOS=--debug arrancar "-PROVEEDOR_URL" "MODELO_CHAT=$MODELO" || true
  parar
  registro_app debug "./mvnw spring-boot:run -Dspring-boot.run.arguments=--debug (parado en cuanto arranca)" \
    "OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; SERVER_PORT=$PUERTO"
  local completo=$SALIDAS/$(printf '%02d' "$n")-debug.txt
  siguiente debug-openai
  {
    echo "Recorte de $(basename "$completo"): del informe de condiciones, los bloques"
    echo "de las autoconfiguraciones de OpenAI (las que empiezan por OpenAi), en las"
    echo "coincidencias positivas y en las negativas."
    echo
    awk '
      /^Positive matches:/ || /^Negative matches:/ { print; print "-----------------"; print ""; seccion = 1; next }
      /^Exclusions:/ { seccion = 0 }
      seccion && /^   [A-Za-z]/ { bloque = ($0 ~ /^   OpenAi/) }
      seccion && bloque { print }
    ' "$completo"
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Preguntar por el catálogo"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  pregunta perifericos "¿Qué productos vende una tienda de periféricos?" "$env_modelo"
  pregunta precio-teclado "¿Cuánto cuesta el teclado mecánico?" "$env_modelo"
  paso producto-1 "curl -s localhost:$PUERTO/productos/1" curl -s "localhost:$PUERTO/productos/1"
  parar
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
  echo "Pruebas: $(grep -h -E '^\[INFO\] Tests run:' "$SALIDAS"/*-verify-con-propiedades.txt | tail -1 | sed 's/^\[INFO\] //')"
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
