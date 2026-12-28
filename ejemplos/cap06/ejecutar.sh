#!/usr/bin/env bash
# ejemplos/cap06/ejecutar.sh — los pasos del capítulo 6 en el orden del
# texto: la búsqueda por palabras que no encuentra «algo para escribir»; el
# precio, el origen y la política de datos del modelo de embeddings, el uso
# de la clave antes de pedir nada, el primer embedding con la cuarta
# propiedad (y con dimensions=256, que no cambia nada) y el modelo de chat
# puesto como modelo de embeddings; Distancias y Cap06Test, la tabla de
# distancias de SimilitudDemo y un texto más largo que la ventana de 512
# tokens; un vector de otra dimensión contra Distancias, SimilitudDemo otra
# vez (los vectores se han perdido y se piden de nuevo) y lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), jshell (el de esa
# Java), git, curl, jq, python3, lsof, red y la clave de la API en
# OPENROUTER_API_KEY, con créditos: el modelo de embeddings del libro,
# intfloat/multilingual-e5-large, es de pago (0,01 $ por millón de tokens).
# La clave no se escribe en ningún fichero: al terminar, el guion la busca
# en salidas/ y, si estuviera, las borra todas.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap06 del repositorio,
# que se borra y se crea de nuevo) desde ejemplos/cap05/catalogo del commit
# REF (por defecto HEAD), sacado con git archive: el estado en que lo deja
# el capítulo 5, no el árbol de trabajo. Los manuales y las políticas se
# leen de ejemplos/documentos del mismo commit. Sobre esa copia aplica los
# pasos con las órdenes del texto (curl, ./mvnw spring-boot:run, ./mvnw
# verify, jshell) y con los ficheros de pasos/, en este orden:
# application.properties (spring.ai.openai.embedding.model),
# application-similitud.properties (el perfil de SimilitudDemo) y
# SimilitudDemo-1.java (el primer embedding); Distancias.java y
# Cap06Test.java; SimilitudDemo.java (la tabla de distancias). No lee ni
# escribe ejemplos/cap06/catalogo. Al final compara OBRA/catalogo con
# ejemplos/cap06/catalogo del commit REF, sacado con git archive, y lo
# guarda en salidas/final-diff.txt; con el argumento comparar, solo hace
# esa comparación sobre el OBRA de una ejecución anterior, y añade el
# resultado al final de salidas/terminal.txt. Maven no rehace
# ningún bloqueo de dependencias: las versiones salen del pom.xml y de los
# BOM de Spring Boot 4.2.1 y Spring AI 2.1.1.
#
# catalogo arranca como servidor web solo en la apertura, en el puerto
# PUERTO (por defecto 8080, por SERVER_PORT); el guion se para si está
# ocupado. Con el perfil similitud no abre ningún puerto: SimilitudDemo
# escribe en la terminal y la aplicación termina. Las llamadas al proveedor
# pasan por registro.py, en 127.0.0.1, que las reenvía a https://openrouter.ai
# sin cambiar ruta, cuerpo ni clave, corta cualquier modelo que no acabe en
# :free y no sea intfloat/multilingual-e5-large, y guarda cada petición y su
# respuesta, sin la cabecera Authorization y con los vectores recortados a
# sus cuatro primeros números, en salidas/registro.jsonl. Las salidas del
# modelo de embeddings no pasan por RegistroSalidasAdvisor, que solo ve el
# cliente de chat: las guarda este guion, con la fecha en la cabecera y el
# modelo que devuelve EmbeddingResponseMetadata en la salida del programa.
# Antes de la primera petición y al final lee el uso de la clave en
# /api/v1/key, y sale con error si ha subido más de TOPE dólares (por
# defecto 1, el límite que tiene además la propia clave del libro).
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución, con una cabecera (fecha, orden y lo que el paso necesita
# saber) y la salida real; las ejecuciones de SimilitudDemo, además, en
# NN-nombre-recortada.txt, sin las líneas de Maven. Las rutas de OBRA se
# cambian por «…», la carpeta personal por «~» y el usuario de la máquina
# por «…». Lo que escribe en la terminal queda en salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap06}
REF=${REF:-HEAD}
PUERTO=${PUERTO:-8080}
TOPE=${TOPE:-1}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
EMBEDDINGS=intfloat/multilingual-e5-large
EMBEDDINGS_FECHADO=intfloat/multilingual-e5-large-20251117
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
PROYECTO=$OBRA/catalogo
ASISTENTE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
POLITICAS=../documentos/politicas   # desde catalogo
LARGOS="$POLITICAS/garantia.md $POLITICAS/devoluciones.md $POLITICAS/envios.md"

recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap06|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/catalogo frente a ejemplos/cap06/catalogo del commit REF.
comparar() {
  local tmp arbol
  if ! git -C "$REPO" cat-file -e "$REF:ejemplos/cap06/catalogo" 2>/dev/null; then
    echo "ejemplos/cap06/catalogo no está en $REF: haz commit y lanza" >&2
    echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
    return 1
  fi
  [[ -d "$PROYECTO" ]] || { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  arbol=$(git -C "$REPO" rev-parse "$REF:ejemplos/cap06/catalogo")
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap06/catalogo | tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: diff -r --exclude=target <ejemplos/cap06/catalogo de $REF> …/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse $REF:ejemplos/cap06/catalogo)"
    echo
    if diff -r --exclude=target "$tmp/ejemplos/cap06/catalogo" "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "$tmp"
  if grep -q '^Sin diferencias\.$' "$SALIDAS/final-diff.txt"; then
    echo "Comparación con ejemplos/cap06/catalogo de $REF: sin diferencias."
  else
    echo "Comparación con ejemplos/cap06/catalogo de $REF: hay diferencias" \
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
for programa in git curl jq python3 java jshell lsof; do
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
for ruta in ejemplos/cap05/catalogo/pom.xml ejemplos/documentos/politicas/garantia.md; do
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
parar_procesos() {  # catalogo y registro.py, si siguen vivos
  if [[ -n "$app" ]]; then kill -TERM -- -"$app" 2>/dev/null || true; fi
  if [[ -n "$registro" ]]; then kill -TERM -- -"$registro" 2>/dev/null || true; fi
}
trap 'parar_procesos; rm -rf "$tmp"' EXIT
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
# respuesta, el modelo, los tokens, el coste, el origen y los vectores.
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
      ($t[] | length as $n | gsub("\n+"; " ") |
        "    «\(if $n > 60 then .[0:60] + "…» (\($n) caracteres; los saltos de línea, como espacios)" else . + "»" end)")
     else empty end),
    ((.respuesta | fromjson?) as $r |
      if $r.data then
        "  Respuesta: modelo \($r.model), origen \($r.provider // "-"); \($r.data | length) \(if ($r.data | length) == 1 then "vector" else "vectores" end) de dimensión \($r.data[0].dimension); tokens: \($r.usage.prompt_tokens); coste: \($r.usage.cost)"
      elif $r.error then "  Error: \($r.error.message)"
      else empty end)'
}

# paso <nombre> <orden en texto> <orden…>: la ejecuta en OBRA/catalogo y
# guarda su salida (también la de error) con la cabecera y el código.
# PASO_MODELO, si está, va a la cabecera; si es «registro», la cabecera
# lleva lo que vio registro.py durante el paso.
paso() {
  local nombre=$1 orden=$2 codigo antes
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
    if [[ "${PASO_MODELO:-}" == registro ]]; then
      echo "Peticiones que vio registro.py: $(($(lineas_registro) - antes + 1))"
      visto "$antes"
    elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
    echo
    recorta < "$tmp/salida"
  } > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# arrancar <entorno…>: ./mvnw spring-boot:run en segundo plano, como
# servidor web, con las variables indicadas, hasta que arranca o falla.
arrancar() {
  local i
  arranques=$((arranques + 1))
  log="$tmp/app-$arranques.log"
  set -m
  (cd "$PROYECTO" && exec env "$@" SERVER_PORT="$PUERTO" ./mvnw spring-boot:run) \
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

# consulta <nombre> <orden del texto> <orden…>: una orden que no pasa por
# catalogo (curl contra OpenRouter o contra catalogo arrancado), con su
# cabecera.
consulta() {
  local nombre=$1 orden=$2
  shift 2
  siguiente "$nombre"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $orden"
    echo
    "$@"
  } > "$fichero"
  guardado
}

# demo <nombre> <qué se ve> <MODELO_EMBEDDINGS> [argumentos de la aplicación]:
# ./mvnw spring-boot:run con el perfil similitud, por registro.py, y su
# recorte sin las líneas de Maven.
demo() {
  local nombre=$1 que=$2 emb=$3 argumentos=${4:-} orden completo
  local maven=(./mvnw spring-boot:run -Dspring-boot.run.profiles=similitud)
  orden="./mvnw spring-boot:run -Dspring-boot.run.profiles=similitud"
  if [[ -n "$argumentos" ]]; then
    maven+=("-Dspring-boot.run.arguments=$argumentos")
    orden="$orden -Dspring-boot.run.arguments=\"$argumentos\""
  fi
  orden="$orden (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$emb; PROVEEDOR_URL=$via, registro.py, que reenvía a $URL; $que)"
  PASO_MODELO=registro paso "$nombre" "$orden" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$emb" \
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

corte() {  # corte <fichero>: Surefire y el resultado de Maven
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? )' "$1" | cut -c1-240 || true
}

verificar() {  # verificar <nombre> <qué>: ./mvnw verify sin modelo y su recorte
  local completo
  PASO_MODELO="sin modelo: ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL" \
    paso "$1" "./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; $2)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL ./mvnw verify
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire y el resultado"
    echo "de Maven, cortadas a 240 caracteres."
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

principal() {
  set -e
  trap parar_procesos EXIT
  echo "Pasos del capítulo 6 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de embeddings: $EMBEDDINGS ($hoy_embeddings)"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy_embeddings" == "$EMBEDDINGS_FECHADO" ]] || echo "Aviso: $EMBEDDINGS sirve hoy $hoy_embeddings, no $EMBEDDINGS_FECHADO."
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "catalogo de partida: ejemplos/cap05/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo
  local uso_antes uso_despues registro_puerto env_web i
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
  env_web="OPENROUTER_API_KEY y MODELO_CHAT=$MODELO; PROVEEDOR_URL=$via (registro.py)"

  echo "El catalogo del capítulo 5"
  git -C "$REPO" archive "$REF" ejemplos/cap05/catalogo ejemplos/documentos/manuales \
    ejemplos/documentos/politicas | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap05/catalogo" "$OBRA/"
  mkdir -p "$OBRA/documentos"
  cp -R "$tmp/ejemplos/documentos/manuales" "$tmp/ejemplos/documentos/politicas" "$OBRA/documentos/"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap05/catalogo ejemplos/documentos/manuales"
    echo "ejemplos/documentos/politicas, copiados a catalogo/ y documentos/"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find catalogo documentos -type f | sort):"
    (cd "$OBRA" && find catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  echo

  echo "Buscar por palabras"
  arrancar "MODELO_CHAT=$MODELO" "PROVEEDOR_URL=$via" || true
  consulta productos "curl -s localhost:$PUERTO/productos | jq (catalogo: ./mvnw spring-boot:run; $env_web)" \
    sh -c "curl -s localhost:$PUERTO/productos | jq"
  consulta productos-escribir "curl -s localhost:$PUERTO/productos | jq '[.[] | select(.nombre | test(\"escribir\"; \"i\"))]'" \
    sh -c "curl -s localhost:$PUERTO/productos | jq '[.[] | select(.nombre | test(\"escribir\"; \"i\"))]'"
  parar
  echo

  echo "Pedir un embedding"
  consulta modelo-embeddings "curl -s '$URL/models?output_modalities=embeddings' | jq '.data[] | select(.id == \"$EMBEDDINGS\") | {id, canonical_slug, context_length, pricing}' (la lista se leyó al empezar el guion)" \
    jq --arg m "$EMBEDDINGS" '.data[] | select(.id == $m) | {id, canonical_slug, context_length, pricing}' "$tmp/lista-embeddings.json"
  consulta origen "curl -s $URL/models/$EMBEDDINGS/endpoints | jq '.data.endpoints[] | {name, provider_name, context_length, pricing: .pricing.prompt}'; y la fila de DeepInfra de la tabla de openrouter.ai/docs/guides/privacy/provider-logging, que la página lee de https://openrouter.ai/api/frontend/v1/public/catalog/all-providers" \
    sh -c "curl -s '$URL/models/$EMBEDDINGS/endpoints' | jq '.data.endpoints[] | {name, provider_name, context_length, pricing: .pricing.prompt}'; echo; curl -s https://openrouter.ai/api/frontend/v1/public/catalog/all-providers | jq '[.. | objects | select(.name? == \"DeepInfra\" and .dataPolicy?)] | first | {name, dataPolicy: (.dataPolicy | {training, retainsPrompts, canPublish, privacyPolicyURL})}'"
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier}'"
  cp "$PASOS/application.properties" "$PASOS/application-similitud.properties" \
    "$PROYECTO/$RECURSOS/"
  cp "$PASOS/SimilitudDemo-1.java" "$PROYECTO/$ASISTENTE/SimilitudDemo.java"
  demo primer-embedding "SimilitudDemo con embed y embedForResponse" "$EMBEDDINGS"
  demo dimensiones "con spring.ai.openai.embedding.dimensions=256" "$EMBEDDINGS" \
    "--spring.ai.openai.embedding.dimensions=256"
  demo modelo-de-chat "el modelo de chat del libro puesto como modelo de embeddings" "$MODELO"
  echo

  echo "Distancia y similitud"
  cp "$PASOS/Distancias.java" "$PROYECTO/$ASISTENTE/"
  mkdir -p "$PROYECTO/$PRUEBAS"
  cp "$PASOS/Cap06Test.java" "$PROYECTO/$PRUEBAS/"
  verificar verify "Cap06Test sobre Distancias"
  cp "$PASOS/SimilitudDemo.java" "$PROYECTO/$ASISTENTE/"
  demo similitud "SimilitudDemo con la tabla de distancias" "$EMBEDDINGS"
  demo texto-largo "tres políticas que se van uniendo en un texto" "$EMBEDDINGS" "$LARGOS"
  echo

  echo "Lo que un embedding no distingue"
  siguiente dos-modelos
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: jshell --class-path target/classes, con estas dos líneas:"
    echo "  import com.ejemplo.catalogo.asistente.Distancias;"
    echo "  Distancias.coseno(new float[1536], new float[1024])"
    echo "(1.536, la dimensión de text-embedding-ada-002; 1.024, la del modelo del libro)"
    echo
    (cd "$PROYECTO" && printf '%s\n' 'import com.ejemplo.catalogo.asistente.Distancias;' \
      'Distancias.coseno(new float[1536], new float[1024])' |
      jshell -q --class-path target/classes - 2>&1) | recorta; } > "$fichero"
  guardado
  demo similitud-otra-vez "SimilitudDemo otra vez: los vectores de la ejecución anterior se perdieron al terminar" "$EMBEDDINGS"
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
