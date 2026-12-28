#!/usr/bin/env bash
# ejemplos/cap05/ejecutar.sh — los pasos del capítulo 5 en el orden del
# texto: el tiempo agotado contra el proveedor falso, los reintentos del SDK
# (429, Retry-After, max-retries, spring.ai.retry.*, chat.max-retries, una
# clave que no vale, un modelo gratuito que ya no está en OpenRouter y otro
# mal escrito), el registro de salidas con RegistroSalidasAdvisor, el cambio
# de modelo con el perfil segundo-modelo (los diez correos con los dos
# modelos, comparados campo a campo, y el primer 429 real del lote, si lo
# hay), la lista de modelos gratuitos del día, lo que cuesta una llamada y
# la pregunta del cierre sobre el KM-87.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, lsof, red y la clave de la API en OPENROUTER_API_KEY. La clave no
# se escribe en ningún fichero y no llega nunca al proveedor falso, que
# recibe la suya, clave-del-proveedor-falso: al terminar, el guion la busca
# en salidas/ y, si estuviera, las borra todas.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap05 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap04/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 4, no el árbol de trabajo. Los correos se leen de
# ejemplos/documentos/correos del mismo commit. Sobre esa copia aplica los
# pasos con las órdenes del texto (java ProveedorFalso.java, ./mvnw
# spring-boot:run, curl, ./mvnw verify) y con los ficheros de pasos/, en
# este orden: ProveedorFalso.java (el tiempo agotado y los reintentos);
# application-1.properties (max-retries=2) y Cap05Test-1.java;
# RegistroSalidasAdvisor.java, ListaModelos.java, RegistroSalidasConfig.java,
# AsistenteService.java, FichasService.java, application.properties
# (asistente.registro-salidas.carpeta), gitignore (salidas/) y Cap05Test.java
# (el registro de salidas); y application-segundo-modelo.properties (el
# cambio de modelo). No lee ni escribe ejemplos/cap05/catalogo. Al final
# compara OBRA/catalogo con ejemplos/cap05/catalogo del commit REF, sacado
# con git archive, y lo guarda en salidas/final-diff.txt; con el argumento
# comparar, solo hace esa comparación sobre el OBRA de una ejecución
# anterior. Maven no rehace ningún bloqueo de dependencias: las versiones
# salen del pom.xml y de los BOM de Spring Boot 4.2.1 y Spring AI 2.1.1.
#
# catalogo arranca en el puerto PUERTO (por defecto 8080, por SERVER_PORT)
# y el proveedor falso en PUERTO_FALSO (por defecto 9090), los del texto; el
# guion se para si alguno está ocupado. Las llamadas al modelo real pasan
# por registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai sin
# cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y guarda cada petición y su respuesta, sin la cabecera
# Authorization, en salidas/registro.jsonl (de los GET de la lista de
# modelos, solo el tamaño). Los dos lotes de diez correos quedan además en
# salidas/NN-nombre.jsonl; medir.py mide cada uno con esperadas.json, como
# el capítulo 4, y comparar.py los pone campo a campo. Lo que escribe
# RegistroSalidasAdvisor en OBRA/catalogo/salidas/ pasa al terminar a
# salidas/registro-salidas/, con la misma carpeta por día.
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
OBRA=${OBRA:-$REPO/.prueba/cap05}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
PUERTO_FALSO=${PUERTO_FALSO:-9090}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
SEGUNDO=particle-ai/particle-1:free
SEGUNDO_FECHADO=particle-ai/particle-1-20261027
DESAPARECIDO=scaledown/toolcall-fast:free   # en la lista del 2026-12-22, no en la del 24
MAL_ESCRITO=nvidia/nemotron-3.5-super-v1:free  # v1 por vl
DE_PAGO=nvidia/nemotron-3.5-super-vl        # la variante de pago del modelo del libro
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/catalogo
CORREOS=$OBRA/documentos/correos
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
FALSO=$PRUEBAS/ProveedorFalso.java
CLAVE_FALSA=clave-del-proveedor-falso
PREGUNTA='¿Tenéis webcams?'
KM87='¿Qué dice el manual del teclado sobre el KM-87?'

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap05|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/catalogo frente a ejemplos/cap05/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap05/catalogo" 2>/dev/null; then
    echo "ejemplos/cap05/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap05/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap05/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap05/catalogo de $REF> …/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap05/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap05/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap05/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap05/catalogo de $REF: hay diferencias" \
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
for ruta in ejemplos/cap04/catalogo/pom.xml ejemplos/documentos/correos/esperadas.json; do
  if ! git -C "$REPO" cat-file -e "$REF:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
for p in "$PUERTO" "$PUERTO_FALSO"; do
  if lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "El puerto $p está ocupado: lanza el guion con PUERTO=<otro libre>" >&2
    echo "o PUERTO_FALSO=<otro libre>." >&2
    exit 1
  fi
done

tmp=$(mktemp -d)
app=""
registro=""
falso=""
log=""
falso_log=""
arranques=0
falsos=0
RUN_ARGS=()
parar_procesos() {  # catalogo, registro.py y el proveedor falso, si siguen vivos
  if [[ -n "$app" ]]; then kill -TERM -- -"$app" 2>/dev/null || true; fi
  if [[ -n "$registro" ]]; then kill -TERM -- -"$registro" 2>/dev/null || true; fi
  if [[ -n "$falso" ]]; then kill -TERM -- -"$falso" 2>/dev/null || true; fi
}
trap 'parar_procesos; rm -rf "$tmp"' EXIT
mkdir -p "$SALIDAS"
rm -f "$SALIDAS"/*.txt "$SALIDAS"/*.jsonl
rm -rf "$SALIDAS/registro-salidas"
rm -rf "$OBRA"
mkdir -p "$OBRA"
n=0

# La lista de modelos del día, para las cabeceras: no necesita clave.
curl -s "$URL/models" -o "$tmp/lista.json"
hoy=$(jq -r --arg m "$MODELO" \
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista.json" | sed -n 1p)
hoy_segundo=$(jq -r --arg m "$SEGUNDO" \
  '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' "$tmp/lista.json" | sed -n 1p)
for m in "$hoy" "$hoy_segundo"; do
  if [[ "$m" == "no está" ]]; then
    echo "Uno de los dos modelos ya no está en $URL/models: elige otro" >&2
    echo "gratuito (los que acaban en :free) y cámbialo en MODELO o SEGUNDO." >&2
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

segundos() {  # segundos <s con punto>: con un decimal y coma
  awk -v x="$1" 'BEGIN { printf "%.1f", x }' | tr . ,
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
      "  Opciones del cuerpo: \([.peticion | to_entries[] | select(.key | IN("max_tokens", "temperature", "seed")) | "\(.key) \(.value)"] | if length == 0 then "ninguna" else join(", ") end)",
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

# breve <desde>: una línea por petición a chat/completions que vio registro.py.
breve() {
  tail -n +"$1" "$SALIDAS/registro.jsonl" |
    jq -r 'select(.metodo == "POST") | ((.respuesta | fromjson?) // {}) as $r |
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
# variables indicadas (VAR=valor o -VAR para quitarla) y los argumentos de
# Maven de RUN_ARGS, hasta que arranca o falla. Cada arranque escribe su
# propio registro ($log).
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
    ./mvnw spring-boot:run ${RUN_ARGS[@]+"${RUN_ARGS[@]}"}) > "$log" 2>&1 &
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

# falso_arrancar <respuesta…>: el proveedor falso del texto, desde
# OBRA/catalogo, en PUERTO_FALSO, hasta que escucha.
falso_arrancar() {
  local i
  falsos=$((falsos + 1))
  falso_log="$tmp/falso-$falsos.log"
  set -m
  (cd "$PROYECTO" && exec java "$FALSO" "$PUERTO_FALSO" "$@") > "$falso_log" 2>&1 &
  falso=$!
  set +m
  for i in $(seq 60); do
    grep -q '^Proveedor falso en ' "$falso_log" && return 0
    kill -0 "$falso" 2>/dev/null || { cat "$falso_log" >&2; return 1; }
    sleep 1
  done
  echo "El proveedor falso no ha arrancado en 60 s." >&2
  return 1
}

falso_parar() {
  local i
  [[ -n "$falso" ]] || return 0
  kill -TERM -- -"$falso" 2>/dev/null || true
  wait "$falso" 2>/dev/null || true
  falso=""
  for i in $(seq 30); do
    lsof -nP -iTCP:"$PUERTO_FALSO" -sTCP:LISTEN >/dev/null 2>&1 || return 0
    sleep 1
  done
}

# falso_guardar <nombre> <respuesta…>: lo que escribió el proveedor falso.
falso_guardar() {
  local nombre=$1
  shift
  siguiente "$nombre"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: java $FALSO $PUERTO_FALSO $*"
    echo "(en segundo plano, desde catalogo, mientras dura el paso anterior)"
    echo "Peticiones a chat/completions: $(grep -c 'POST /v1/chat/completions' "$falso_log" || true)"
    echo
    recorta < "$falso_log"
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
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

# error_registro <nombre>: del registro de la aplicación que acaba de
# pararse, la excepción que recibe Spring MVC (de su línea ERROR) y la causa
# raíz, la primera línea de la pila de llamadas que escribe después.
error_registro() {
  siguiente "$1"
  { echo "Recorte de lo que escribió catalogo (./mvnw spring-boot:run) en el"
    echo "paso anterior: la excepción de la línea ERROR y la causa raíz."
    echo
    grep -m1 -E '^[0-9-]+T.* ERROR ' "$log" | recorta |
      sed -E 's/^.*threw exception \[(.*)\] with root cause$/Excepción: \1/'
    awk 'f && NF { print "Causa raíz: " $0; exit } / ERROR .*with root cause$/ { f = 1 }' "$log" | recorta
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
}

# pregunta <nombre> <texto> <cómo está arrancado catalogo>: la orden del
# texto con curl contra GET /asistente/pregunta; la cabecera lleva lo que
# vio registro.py, si catalogo habla con él.
pregunta() {
  local nombre=$1 texto=$2 entorno=$3 antes medida http seg
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  rm -f "$tmp/respuesta"
  medida=$(curl -s -G "localhost:$PUERTO/asistente/pregunta" --max-time 1800 \
    --data-urlencode "texto=$texto" -o "$tmp/respuesta" \
    -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(segundos "${medida#* }")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s -G localhost:$PUERTO/asistente/pregunta --data-urlencode 'texto=$texto'"
    echo "catalogo: $entorno"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    if [[ "$(lineas_registro)" -ge "$antes" ]]; then
      echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1))"
      visto "$antes"
    fi
    echo
    if [[ -f "$tmp/respuesta" ]]; then cat "$tmp/respuesta"; echo; fi
  } > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (cat "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

# con_falso <nombre> <qué se ve> <argumentos> <respuesta…>: el proveedor
# falso con esas respuestas, catalogo contra él (con los argumentos de
# spring-boot:run, si los hay, y las variables de EXTRA_ENV) y la pregunta
# del texto; guarda la respuesta, lo que vio el proveedor falso y el error
# del registro de catalogo, si lo hay.
con_falso() {
  local nombre=$1 que=$2 argumentos=$3 entorno orden clave
  shift 3
  clave=${CLAVE_PARA_FALSO:-$CLAVE_FALSA}
  RUN_ARGS=()
  orden="./mvnw spring-boot:run"
  if [[ -n "$argumentos" ]]; then
    RUN_ARGS=("-Dspring-boot.run.arguments=$argumentos")
    orden="$orden -Dspring-boot.run.arguments=\"$argumentos\""
  fi
  entorno="$orden con PROVEEDOR_URL=http://127.0.0.1:$PUERTO_FALSO/v1, OPENROUTER_API_KEY=$clave y MODELO_CHAT=$MODELO; $que"
  falso_arrancar "$@"
  arrancar "PROVEEDOR_URL=http://127.0.0.1:$PUERTO_FALSO/v1" \
    "OPENROUTER_API_KEY=$clave" "MODELO_CHAT=$MODELO" || true
  pregunta "$nombre" "$PREGUNTA" "$entorno"
  parar
  RUN_ARGS=()
  falso_parar
  falso_guardar "$nombre-falso" "$@"
  if grep -q -E '^[0-9-]+T.* ERROR ' "$log"; then
    error_registro "$nombre-error"
  fi
}

# post_ficha <correo>: la petición; deja el cuerpo en $tmp/respuesta y
# «código segundos» en medida.
post_ficha() {
  rm -f "$tmp/respuesta"
  medida=$(curl -s "localhost:$PUERTO/asistente/fichas" --max-time 1800 \
    -H 'Content-Type: text/plain' --data-binary @"$CORREOS/$1" \
    -o "$tmp/respuesta" -w '%{http_code} %{time_total}') || true
  http=${medida% *}
  seg=$(segundos "${medida#* }")
}

# ficha <nombre> <correo> <cómo está arrancado catalogo>: la petición del
# texto con curl | jq contra catalogo; la cabecera lleva lo que vio
# registro.py.
ficha() {
  local nombre=$1 correo=$2 entorno=$3 fichero antes
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  post_ficha "$correo"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s localhost:$PUERTO/asistente/fichas -H 'Content-Type: text/plain' --data-binary @../../documentos/correos/$correo | jq"
    echo "catalogo: $entorno"
    echo "Respuesta de catalogo: HTTP $http, en $seg s"
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1))"
    visto "$antes"
    echo
    if jq . "$tmp/respuesta" >/dev/null 2>&1; then jq . "$tmp/respuesta"
    else cat "$tmp/respuesta"; echo; fi
  } > "$fichero"
  printf '%-34s %s %5s s  %s\n' "$(basename "$fichero" .txt)" "$http" "$seg" \
    "$( (cat "$tmp/respuesta" 2>/dev/null || true) | tr -s '[:space:]' ' ' | cut -c1-40)"
}

# diez <nombre> <cómo está arrancado catalogo> <modelo pedido> <fechado>:
# los diez correos, uno tras otro, contra POST /asistente/fichas. Guarda
# NN-nombre.jsonl (una línea por correo, para medir.py y comparar.py),
# NN-nombre.txt (lo mismo para leer, con las peticiones de cada correo) y,
# con medir.py, NN-nombre-medida.txt.
diez() {
  local nombre=$1 entorno=$2 pedido=$3 fechado=$4 lote legible antes c codigos inicio
  siguiente "$nombre"
  legible=$fichero
  lote=${fichero%.txt}.jsonl
  : > "$lote"
  inicio=$(date '+%Y-%m-%d %H:%M:%S %z')
  {
    echo "Fecha: $inicio"
    echo "Orden: for c in ../../documentos/correos/[0-9]*.txt; do curl -s localhost:$PUERTO/asistente/fichas -H 'Content-Type: text/plain' --data-binary @\"\$c\"; echo; done"
    echo "catalogo: $entorno"
    echo "Modelo pedido: $pedido; identificador fechado: $fechado"
    echo
  } > "$legible"
  for c in $(cd "$CORREOS" && ls [0-9][0-9]-*.txt); do
    antes=$(($(lineas_registro) + 1))
    post_ficha "$c"
    codigos=$(tail -n +"$antes" "$SALIDAS/registro.jsonl" | jq -s -c '[.[] | select(.metodo == "POST") | .codigo]')
    [[ -f "$tmp/respuesta" ]] || : > "$tmp/respuesta"
    jq -n -c --arg correo "$c" --arg http "$http" --arg seg "$seg" \
      --argjson peticiones "$codigos" --rawfile cuerpo "$tmp/respuesta" \
      '{correo: $correo, http: ($http | tonumber), segundos: $seg, peticiones: $peticiones, cuerpo: $cuerpo}' \
      >> "$lote"
    {
      echo "$c: HTTP $http, en $seg s; peticiones a chat/completions que vio registro.py: $(echo "$codigos" | jq length)"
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
Lote: $(basename "$lote")
Modelo pedido: $pedido; identificador fechado: $fechado" > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  grep -E '^(Acertados|Nulos|Fichas enteras|Peticiones)' "$fichero" | sed 's/^/  /'
}

# ultima_salida <etiqueta>: el fichero más reciente de RegistroSalidasAdvisor
# con esa etiqueta, relativo a OBRA/catalogo.
ultima_salida() {
  (cd "$PROYECTO" && ls -t salidas/*/*-"$1"-*.json | head -1)
}

# salida_registrada <nombre> <fichero relativo a catalogo> [recortada]: el
# fichero que escribió RegistroSalidasAdvisor, entero o con los mensajes y
# el formato cortados a 60 caracteres.
salida_registrada() {
  local nombre=$1 relativo=$2 modo=${3:-}
  siguiente "$nombre"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    if [[ "$modo" == recortada ]]; then
      echo "Orden: jq 'def corta: if . and length > 60 then .[0:60] + \"…\" else . end; .mensajes[].texto |= corta | .formato |= corta' $relativo"
      echo
      jq 'def corta: if . and length > 60 then .[0:60] + "…" else . end; .mensajes[].texto |= corta | .formato |= corta' "$PROYECTO/$relativo"
    else
      echo "Orden: cat $relativo"
      echo
      cat "$PROYECTO/$relativo"
    fi
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
}

corte() {  # corte <fichero>: Surefire y el resultado de Maven
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? )' "$1" | cut -c1-240 || true
}

verificar() {  # verificar <nombre> <qué>: ./mvnw verify sin modelo y su recorte
  local completo
  PASO_MODELO="sin modelo (ModeloFalso y el proveedor falso): ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT ni PROVEEDOR_URL" \
    paso "$1" "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT ni PROVEEDOR_URL; $2)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u PROVEEDOR_URL ./mvnw verify
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire y el resultado"
    echo "de Maven, cortadas a 240 caracteres."
    echo; corte "$completo"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
}

principal() {
  set -e
  trap parar_procesos EXIT
  echo "Pasos del capítulo 5 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo del libro: $MODELO ($hoy)"
  echo "Segundo modelo: $SEGUNDO ($hoy_segundo)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  [[ "$hoy_segundo" == "$SEGUNDO_FECHADO" ]] || echo "Aviso: $SEGUNDO sirve hoy $hoy_segundo, no $SEGUNDO_FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "catalogo de partida: ejemplos/cap04/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo
  local uso_antes registro_puerto via env_modelo relativo n_libro n_segundo antes_segundo
  uso_antes=$(uso_clave)

  # Las llamadas al modelo real pasan por registro.py (cabecera del guion).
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

  echo "El catalogo del capítulo 4"
  git -C "$REPO" archive "$REF" ejemplos/cap04/catalogo ejemplos/documentos/correos | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap04/catalogo" "$OBRA/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/correos" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap04/catalogo ejemplos/documentos/correos,"
    echo "copiados a catalogo/ y documentos/correos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find catalogo documentos -type f | sort):"
    (cd "$OBRA" && find catalogo documentos -type f | sort)
  } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Tiempo agotado"
  cp "$PASOS/ProveedorFalso.java" "$PROYECTO/$FALSO"
  con_falso timeout "spring.ai.openai.timeout=1s; max-retries sin fijar (3); el proveedor falso tarda 3 s en cada petición" \
    "--spring.ai.openai.timeout=1s" lento:3
  echo

  echo "Reintentar lo que se puede reintentar"
  con_falso reintento "max-retries sin fijar (3); el proveedor falso responde 429 y después 200" \
    "" 429 200
  con_falso retry-after "max-retries sin fijar (3); 429 con Retry-After: 2, 429 con Retry-After: 12 y 200" \
    "" 429:2 429:12 200
  con_falso agotados "max-retries sin fijar (3); el proveedor falso responde siempre 429" \
    "" 429
  con_falso retry-max-attempts "spring.ai.retry.max-attempts=1; 429, 429 y 200" \
    "--spring.ai.retry.max-attempts=1" 429 429 200
  con_falso chat-max-retries "spring.ai.openai.chat.max-retries=0; siempre 429" \
    "--spring.ai.openai.chat.max-retries=0" 429
  con_falso chat-max-retries-3 "spring.ai.openai.max-retries=0 y spring.ai.openai.chat.max-retries=3; siempre 429" \
    "--spring.ai.openai.max-retries=0 --spring.ai.openai.chat.max-retries=3" 429
  CLAVE_PARA_FALSO=clave-inventada con_falso clave "una clave que no es la del proveedor falso; el proveedor falso respondería 200" \
    "" 200
  # El modelo fijado que ya no está, contra OpenRouter de verdad.
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$DESAPARECIDO" || true
  pregunta modelo-desaparecido "$PREGUNTA" \
    "OPENROUTER_API_KEY y MODELO_CHAT=$DESAPARECIDO (en la lista de modelos del 2026-12-22: sí; en $URL/models hoy: $(jq -r --arg m "$DESAPARECIDO" '[.data[].id] | if index($m) then "sí" else "no" end' "$tmp/lista.json")); PROVEEDOR_URL=$via (registro.py)"
  parar
  error_registro modelo-desaparecido-error
  # Un identificador mal escrito (v1 por vl), también contra OpenRouter.
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MAL_ESCRITO" || true
  pregunta modelo-mal-escrito "$PREGUNTA" \
    "OPENROUTER_API_KEY y MODELO_CHAT=$MAL_ESCRITO (en $URL/models hoy: $(jq -r --arg m "$MAL_ESCRITO" '[.data[].id] | if index($m) then "sí" else "no" end' "$tmp/lista.json")); PROVEEDOR_URL=$via (registro.py)"
  parar
  error_registro modelo-mal-escrito-error
  cp "$PASOS/application-1.properties" "$PROYECTO/$RECURSOS/application.properties"
  con_falso reintentos-2 "application.properties con spring.ai.openai.max-retries=2; siempre 429" \
    "" 429
  mkdir -p "$PROYECTO/$PRUEBAS"
  cp "$PASOS/Cap05Test-1.java" "$PROYECTO/$PRUEBAS/Cap05Test.java"
  verificar verify-1 "Cap05Test con el proveedor falso"
  echo

  echo "Registrar cada salida"
  cp "$PASOS/RegistroSalidasAdvisor.java" "$PASOS/ListaModelos.java" \
    "$PASOS/RegistroSalidasConfig.java" "$PASOS/AsistenteService.java" \
    "$PASOS/FichasService.java" "$PROYECTO/$ASISTENTE/"
  cp "$PASOS/application.properties" "$PROYECTO/$RECURSOS/application.properties"
  cp "$PASOS/gitignore" "$PROYECTO/.gitignore"
  cp "$PASOS/Cap05Test.java" "$PROYECTO/$PRUEBAS/Cap05Test.java"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  ficha registro-ficha 01-webcam.txt "$env_modelo; con RegistroSalidasAdvisor"
  parar
  registro_app registro-registro "./mvnw spring-boot:run (parado al terminar el paso anterior)" \
    "$env_modelo; SERVER_PORT=$PUERTO"
  siguiente registro-ls
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: ls -R salidas"
    echo; (cd "$PROYECTO" && ls -R salidas); } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  relativo=$(ultima_salida ficha)
  salida_registrada registro-fichero "$relativo"
  salida_registrada registro-fichero-recortado "$relativo" recortada
  verificar verify "Cap05Test con el registro de salidas"
  echo

  echo "Cambiar de modelo sin tocar el código"
  cp "$PASOS/application-segundo-modelo.properties" "$PROYECTO/$RECURSOS/"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  diez fichas-libro "./mvnw spring-boot:run; $env_modelo" "$MODELO" "$hoy"
  n_libro=$n
  parar
  RUN_ARGS=(-Dspring-boot.run.profiles=segundo-modelo)
  antes_segundo=$(($(lineas_registro) + 1))
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  diez fichas-segundo "./mvnw spring-boot:run -Dspring-boot.run.profiles=segundo-modelo; $env_modelo (el perfil pide $SEGUNDO)" \
    "$SEGUNDO" "$hoy_segundo"
  n_segundo=$n
  parar
  RUN_ARGS=()
  # Siempre una salida, haya o no un ERROR: el segundo modelo puede no
  # agotar los reintentos, y sin ella se correría la numeración de las
  # siguientes, que el texto cita por número.
  if grep -q -E '^[0-9-]+T.* ERROR ' "$log"; then
    error_registro fichas-segundo-error
  else
    siguiente fichas-segundo-error
    { echo "Recorte de lo que escribió catalogo (./mvnw spring-boot:run) en el"
      echo "paso anterior: ninguna línea ERROR (ningún correo agotó los reintentos)."
    } > "$fichero"
    printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  fi
  siguiente 429-real
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: jq 'select(.codigo == 429)' salidas/registro.jsonl, la primera del lote anterior,"
    echo "con su cuerpo de respuesta como JSON (registro.py ya ha quitado el espacio de trabajo)"
    echo "429 en el lote anterior: $(tail -n +"$antes_segundo" "$SALIDAS/registro.jsonl" | jq -s '[.[] | select(.codigo == 429)] | length') de $(tail -n +"$antes_segundo" "$SALIDAS/registro.jsonl" | jq -s '[.[] | select(.metodo == "POST")] | length') peticiones a chat/completions"
    echo
    tail -n +"$antes_segundo" "$SALIDAS/registro.jsonl" |
      jq 'select(.codigo == 429) | {fecha, ruta, codigo, limites, modelo: .peticion.model, respuesta: (.respuesta | fromjson? // .)}' |
      jq -s 'first // "Ningún 429 en el lote."'; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  siguiente comparacion
  python3 "$CARPETA/comparar.py" \
    "$(printf '%s/%02d-fichas-libro.jsonl' "$SALIDAS" $((n_libro - 1)))" \
    "$(printf '%s/%02d-fichas-segundo.jsonl' "$SALIDAS" $((n_segundo - 1)))" \
    "$CORREOS/esperadas.json" \
    "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')
Lotes: $(printf '%02d' $((n_libro - 1)))-fichas-libro.jsonl ($MODELO, $hoy) y $(printf '%02d' $((n_segundo - 1)))-fichas-segundo.jsonl ($SEGUNDO, $hoy_segundo)" \
    > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  grep -E '^(Campos|Con el mismo)' "$fichero" | sed 's/^/  /'
  siguiente registro-hashes
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: jq -r '[.hashPrompt[7:15], .modeloPedido, (.identificadorFechado // \"-\"), (if .error then \"error\" else .motivoParada end)] | @tsv' salidas/*/*-ficha-*.json | sort"
    echo "(las salidas de las fichas que guardó RegistroSalidasAdvisor hasta aquí,"
    echo "una por llamada, con los primeros ocho caracteres del hash del prompt)"
    echo
    (cd "$PROYECTO" && jq -r '[.hashPrompt[7:15], .modeloPedido, (.identificadorFechado // "-"), (if .error then "error" else .motivoParada end)] | @tsv' salidas/*/*-ficha-*.json | sort); } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  siguiente modelos-gratuitos
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: curl -s $URL/models | jq -r '.data[] | select(.id | endswith(\":free\")) | [.id, .canonical_slug, (.expiration_date // \"-\")] | @tsv'"
    echo "(la lista se leyó al empezar el guion)"
    echo
    jq -r '.data[] | select(.id | endswith(":free")) | [.id, .canonical_slug, (.expiration_date // "-")] | @tsv' "$tmp/lista.json"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  echo "Lo que cuesta una llamada"
  siguiente coste
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Salida: $relativo (la ficha de 01-webcam.txt de «Registrar cada salida»)"
    echo "Precios: los de $URL/models, leída al empezar el guion, en dólares por token"
    echo "Orden: jq --slurpfile lista modelos.json '. as \$s | \$lista[0].data[] | select(.id == \"$MODELO\" or .id == \"$DE_PAGO\") | {id, canonical_slug, prompt: .pricing.prompt, completion: .pricing.completion, tokensEntrada: \$s.tokensEntrada, tokensSalida: \$s.tokensSalida, dolares: ((\$s.tokensEntrada * (.pricing.prompt | tonumber) + \$s.tokensSalida * (.pricing.completion | tonumber)) * 1e8 | round / 1e8)}' $relativo"
    echo
    jq --slurpfile lista "$tmp/lista.json" --arg a "$MODELO" --arg b "$DE_PAGO" \
      '. as $s | $lista[0].data[] | select(.id == $a or .id == $b) | {id, canonical_slug, prompt: .pricing.prompt, completion: .pricing.completion, tokensEntrada: $s.tokensEntrada, tokensSalida: $s.tokensSalida, dolares: (($s.tokensEntrada * (.pricing.prompt | tonumber) + $s.tokensSalida * (.pricing.completion | tonumber)) * 1e8 | round / 1e8)}' \
      "$PROYECTO/$relativo"
    echo
    echo "El usage.cost que devolvió OpenRouter en esa petición (registro.jsonl):"
    jq -r --arg h "$(jq -r '.respuesta' "$PROYECTO/$relativo")" \
      'select(.metodo == "POST") | (.respuesta | fromjson?) | select(.choices[0].message.content == $h) | .usage.cost' \
      "$SALIDAS/registro.jsonl" | head -1; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  arrancar "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" || true
  pregunta km87 "$KM87" "$env_modelo; con RegistroSalidasAdvisor"
  parar
  salida_registrada km87-fichero "$(ultima_salida pregunta)" recortada
  echo

  PASO_MODELO=registro paso verify-modelo \
    "./mvnw verify -Dgroups=modelo ($env_modelo)" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" ./mvnw verify -Dgroups=modelo
  local completo
  completo=$(anterior 0)
  siguiente verify-modelo-recortada
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire y el resultado"
    echo "de Maven, cortadas a 240 caracteres."
    echo; corte "$completo"; } > "$fichero"
  printf '%-34s guardado\n' "$(basename "$fichero" .txt)"
  echo

  kill -TERM -- -"$registro" 2>/dev/null || true
  wait "$registro" 2>/dev/null || true
  registro=""
  mkdir -p "$SALIDAS/registro-salidas"
  cp -R "$PROYECTO/salidas/." "$SALIDAS/registro-salidas/"
  rm -rf "$PROYECTO/salidas"
  echo "Salidas de RegistroSalidasAdvisor: $(find "$SALIDAS/registro-salidas" -name '*.json' | wc -l | tr -d ' '), copiadas a salidas/registro-salidas/"
  local uso_despues
  uso_despues=$(uso_clave)
  if [[ "$uso_antes" == "$uso_despues" ]]; then
    echo "Uso de la clave: el mismo antes y después ($uso_despues $): coste 0 €."
  else
    echo "Uso de la clave: $uso_antes $ antes y $uso_despues $ después: ha cambiado."
  fi
  echo "Peticiones que vio registro.py: $(lineas_registro) ($(jq -s '[.[] | select(.metodo == "POST")] | length' "$SALIDAS/registro.jsonl") a chat/completions)"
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
  rm -rf "$SALIDAS/registro-salidas"
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
