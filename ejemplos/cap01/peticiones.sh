#!/usr/bin/env bash
# ejemplos/cap01/peticiones.sh — las peticiones del capítulo 1, en el orden
# del texto, con curl y sin Java.
#
# Necesita curl, jq y la clave de la API en OPENROUTER_API_KEY. La clave no
# se escribe en ningún fichero: al terminar, el guion comprueba que no está
# en salidas/ y, si estuviera, las borra.
#
# Cada respuesta queda en salidas/NN-nombre.txt, numerada en el orden de
# ejecución, con una cabecera (fecha, orden, clave usada, modelo pedido,
# identificador fechado, parámetros, código HTTP y duración) y el cuerpo
# JSON sin user_id. Lo que escribe en la terminal queda en
# salidas/terminal.txt.
#
# Hace 21 peticiones a chat/completions: 17 a modelos gratuitos y 4 que
# fallan a propósito (la ventana de contexto llena, sin clave, con una
# clave que no existe y con un modelo mal escrito). Sin créditos
# comprados, los modelos gratuitos admiten 50 peticiones al día
# (openrouter.ai/docs/api/reference/limits, consultada el 2026-12-24).
# Si una respuesta es un 429, se guarda aparte (NN-nombre-429-K.txt) y la
# petición se repite tras la espera de Retry-After, hasta cuatro veces.
set -euo pipefail
cd "$(dirname "$0")"

URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
ALIAS='~recursive/flint-latest:free'
PREGUNTA='¿Cuánto cuesta el teclado mecánico? Responde en una frase.'

if [[ -z "${OPENROUTER_API_KEY:-}" ]]; then
  echo "Falta la clave: créala en https://openrouter.ai/settings/keys y" >&2
  echo "expórtala con export OPENROUTER_API_KEY=… antes de lanzar el guion." >&2
  exit 1
fi
for programa in curl jq; do
  command -v "$programa" >/dev/null || { echo "Falta $programa." >&2; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p salidas
rm -f salidas/*.txt salidas/*.json
n=0

# La lista de modelos del día, para las cabeceras: no necesita clave.
curl -s "$URL/models" -o "$tmp/lista.json"
fechado_de() {  # fechado_de <id>: su canonical_slug en la lista, o un aviso
  jq -r --arg m "$1" \
    '(.data[] | select(.id == $m) | .canonical_slug) // "no está en /api/v1/models"' \
    "$tmp/lista.json" | head -1
}
hoy=$(fechado_de "$MODELO")
if [[ "$hoy" == "no está en /api/v1/models" ]]; then
  echo "$MODELO ya no está en la lista de modelos: elige otro gratuito" >&2
  echo "(los que acaban en :free) y cámbialo en peticiones/*.json." >&2
  exit 1
fi
[[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."

decimal() { awk -v x="$1" 'BEGIN { printf "%.1f", x }' | tr . ,; }

cabecera() {  # cabecera <fichero> <orden> <clave> <cuerpo> <http> <segundos>
  local modelo
  modelo=$(jq -r '.model' "$4")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $2"
    echo "Clave: $3"
    echo "Modelo pedido: $modelo"
    echo "Identificador fechado: $(fechado_de "$modelo")"
    echo "Parámetros: $(jq -r '[
        (if has("temperature") then "temperature \(.temperature)" else empty end),
        (if has("seed") then "seed \(.seed)" else empty end),
        (if has("max_tokens") then "max_tokens \(.max_tokens)" else empty end)
      ] | if length == 0 then "ninguno (los del modelo)" else join(", ") end' "$4")"
    echo "HTTP: $5, en $(decimal "$6") s"
    grep -i -E '^(retry-after|x-ratelimit-[a-z-]+):' "$tmp/cabeceras" |
      tr -d '\r' | sed 's/^/Cabecera: /' || true
    echo
  } > "$1"
}

cuerpo_limpio() {  # el cuerpo de la respuesta, sin datos de la cuenta
  if jq -e . "$tmp/respuesta" >/dev/null 2>&1; then
    jq 'del(.user_id)' "$tmp/respuesta"
  else
    cat "$tmp/respuesta"
  fi | sed -E 's/org_[A-Za-z0-9]+/org_…/g; s#/workspaces/[^/" ]+#/workspaces/…#g'
}

resumen() {  # una línea para la terminal
  jq -r 'if .choices then
      "\(.choices[0].finish_reason)  \(.choices[0].message.content // "null"
        | gsub("\\s+"; " ") | .[0:44])"
    else "error: \(.error.message // . | tostring | .[0:44])" end' \
    "$tmp/respuesta" 2>/dev/null || echo "respuesta que no es JSON"
}

# chat <nombre> <cuerpo> [sin-clave | <otra clave>]
# La petición del capítulo: curl -s "$URL/chat/completions" con la clave en
# la cabecera Authorization y el cuerpo de un fichero. El guion añade -D, -o
# y -w para guardar el código HTTP, la duración y las cabeceras de límite.
# Guarda el cuerpo de la respuesta en $tmp/<nombre>.json.
chat() {
  local nombre=$1 cuerpo=$2 auth=() clave="la de OPENROUTER_API_KEY"
  local orden="POST $URL/chat/completions -d @$2" intento=0 medida http seg
  case "${3-}" in
    "") auth=(-H "Authorization: Bearer $OPENROUTER_API_KEY") ;;
    sin-clave) clave="ninguna (sin la cabecera Authorization)" ;;
    *) auth=(-H "Authorization: Bearer $3"); clave="$3 (inventada)" ;;
  esac
  [[ -n "${ORDEN:-}" ]] && orden=$ORDEN
  n=$((n + 1))
  local base
  base=$(printf '%02d-%s' "$n" "$nombre")
  while :; do
    medida=$(curl -s -D "$tmp/cabeceras" -o "$tmp/respuesta" \
      -w '%{http_code} %{time_total}' "$URL/chat/completions" \
      ${auth[@]+"${auth[@]}"} -H "Content-Type: application/json" \
      -d @"$cuerpo")
    http=${medida% *}
    seg=${medida#* }
    if [[ "$http" == 429 && $intento -lt 4 ]]; then
      intento=$((intento + 1))
      cabecera "salidas/$base-429-$intento.txt" "$orden" "$clave" "$cuerpo" "$http" "$seg"
      cuerpo_limpio >> "salidas/$base-429-$intento.txt"
      local espera
      espera=$(grep -i '^retry-after:' "$tmp/cabeceras" | tr -dc '0-9' || true)
      espera=${espera:-10}
      printf '%-26s %s  repito en %s s\n' "$base" "$http" "$espera"
      sleep "$espera"
      continue
    fi
    break
  done
  cabecera "salidas/$base.txt" "$orden" "$clave" "$cuerpo" "$http" "$seg"
  cuerpo_limpio >> "salidas/$base.txt"
  cp "$tmp/respuesta" "$tmp/$nombre.json"
  printf '%-26s %s %5s s  %s\n' "$base" "$http" "$(decimal "$seg")" "$(resumen)"
  ORDEN=
}

# lista <nombre> <orden en texto> <filtro de jq>: una consulta GET guardada
lista() {
  n=$((n + 1))
  local base
  base=$(printf '%02d-%s' "$n" "$1")
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $2"
    echo
    jq "$3" "$tmp/get"
  } > "salidas/$base.txt"
  printf '%-26s %s\n' "$base" "guardada"
}

distintas() {  # distintas <nombre>…: cuántos textos distintos dieron
  for r in "$@"; do jq -c '.choices[0].message.content' "$tmp/$r.json"; done |
    sort -u | wc -l | tr -d ' '
}

principal() {
  set -e
  echo "Peticiones del capítulo 1 contra $URL, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo del libro: $MODELO ($hoy)"
  echo "curl $(curl --version | head -1 | cut -d' ' -f2), $(jq --version)"
  echo

  echo "La misma pregunta, dos veces"
  chat apertura-1 peticiones/precio.json
  chat apertura-2 peticiones/precio.json
  echo

  echo "Texto que entra, texto que sale"
  chat sin-sistema peticiones/sin-sistema.json
  chat dato peticiones/dato.json
  chat sin-historial peticiones/precio.json
  local anotado
  anotado=$(jq -r '.choices[0].message.content // empty' "$tmp/dato.json")
  if [[ -z "$anotado" ]]; then
    echo "La respuesta de dato llegó sin texto: no hay historial que mandar." >&2
    exit 1
  fi
  jq --arg r "$anotado" --arg p "$PREGUNTA" \
    '.messages += [{role: "assistant", content: $r}, {role: "user", content: $p}]' \
    peticiones/dato.json > salidas/con-historial.json
  ORDEN="POST $URL/chat/completions -d @salidas/con-historial.json (el cuerpo de peticiones/dato.json, la respuesta de dato con el rol assistant y la pregunta)"
  chat con-historial salidas/con-historial.json
  echo

  echo "Tokens y ventana de contexto"
  chat frase-es peticiones/frase-es.json
  chat frase-en peticiones/frase-en.json
  curl -s https://openrouter.ai/api/v1/models > "$tmp/get"
  lista modelo-del-libro \
    "curl -s https://openrouter.ai/api/v1/models | jq '.data[] | select(.id == \"$MODELO\") | {id, canonical_slug, context_length, top_provider, supported_parameters}'" \
    ".data[] | select(.id == \"$MODELO\") | {id, canonical_slug, context_length, top_provider, supported_parameters}"
  jq -n --arg m "$MODELO" '{model: $m, max_tokens: 50, messages: [{role: "user",
    content: ("El teclado mecánico cuesta 89,90 euros. " * 110000)}]}' \
    > "$tmp/ventana-llena.json"
  ORDEN="POST $URL/chat/completions con un cuerpo generado: jq -n '{model: \"$MODELO\", max_tokens: 50, messages: [{role: \"user\", content: (\"El teclado mecánico cuesta 89,90 euros. \" * 110000)}]}' ($(wc -c < "$tmp/ventana-llena.json" | tr -d ' ') bytes)"
  chat ventana-llena "$tmp/ventana-llena.json"
  chat corto peticiones/corto.json
  echo

  echo "Por qué la respuesta cambia"
  chat temperatura-07-1 peticiones/precio-temperatura.json
  chat temperatura-07-2 peticiones/precio-temperatura.json
  chat temperatura-07-3 peticiones/precio-temperatura.json
  chat semilla-1 peticiones/precio-semilla.json
  chat semilla-2 peticiones/precio-semilla.json
  chat semilla-3 peticiones/precio-semilla.json
  echo "Temperatura 0,7: $(distintas temperatura-07-1 temperatura-07-2 temperatura-07-3) textos distintos de 3."
  echo "Temperatura 0 y semilla 42: $(distintas semilla-1 semilla-2 semilla-3) textos distintos de 3."
  echo

  echo "Proveedores, OpenRouter y modelos gratuitos"
  curl -s https://openrouter.ai/api/v1/models > "$tmp/get"
  cp "$tmp/get" salidas/modelos.json
  lista modelos-gratuitos \
    "curl -s https://openrouter.ai/api/v1/models | jq '[.data[] | select(.id | endswith(\":free\")) | {id, canonical_slug, context_length}]'" \
    '[.data[] | select(.id | endswith(":free")) | {id, canonical_slug, context_length}]'
  echo "Modelos en la lista: $(jq '.data | length' "$tmp/get"); gratuitos: $(jq '[.data[] | select(.id | endswith(":free"))] | length' "$tmp/get")."
  curl -s https://openrouter.ai/api/v1/key \
    -H "Authorization: Bearer $OPENROUTER_API_KEY" > "$tmp/get"
  lista clave-y-limites \
    "curl -s https://openrouter.ai/api/v1/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {is_free_tier, free_model_daily_requests}'" \
    '.data | {is_free_tier, free_model_daily_requests}'
  curl -s https://openrouter.ai/api/v1/models > "$tmp/get"
  if [[ "$(fechado_de "$ALIAS")" == "no está en /api/v1/models" ]]; then
    echo "$ALIAS ya no está en la lista: el contraejemplo del alias no se hace."
  else
    lista alias-en-la-lista \
      "curl -s https://openrouter.ai/api/v1/models | jq '.data[] | select(.id == \"$ALIAS\") | {id, canonical_slug, alias_target}'" \
      ".data[] | select(.id == \"$ALIAS\") | {id, canonical_slug, alias_target}"
    chat alias peticiones/alias.json
  fi
  echo

  echo "La primera petición"
  chat primera peticiones/primera.json
  chat sin-clave peticiones/primera.json sin-clave
  chat clave-que-no-existe peticiones/primera.json sk-or-v1-clave-que-no-existe
  local mal
  mal=$(jq -r '.model' peticiones/modelo-mal-escrito.json)
  if [[ "$(fechado_de "$mal")" != "no está en /api/v1/models" ]]; then
    echo "$mal existe hoy en la lista: no lo pido como modelo que no existe." >&2
    exit 1
  fi
  chat modelo-mal-escrito peticiones/modelo-mal-escrito.json
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=$?
set -e
cp "$tmp/terminal.txt" salidas/terminal.txt

if grep -rqF -- "$OPENROUTER_API_KEY" salidas; then
  rm -f salidas/*.txt salidas/*.json
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit $estado
