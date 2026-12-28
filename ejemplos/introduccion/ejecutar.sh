#!/usr/bin/env bash
# ejemplos/introduccion/ejecutar.sh — comprueba lo que la introducción
# enseña y dice: el asistente terminado (el estado del capítulo 19) pasa
# sus pruebas sin clave y repite, desde un volumen nuevo, la pregunta con
# su cita y el alta que espera confirmación; y suma lo que han hecho y
# costado los guiones (coste.py).
#
# La introducción enseña las respuestas guardadas por el guion del 19
# (ejemplos/cap19/salidas/34 a 37); las de este guion son la repetición,
# con otra redacción y la misma cita y la misma ficha.
#
# Necesita Java 25 (Temurin 25.0.5.1+2), git, curl, jq, openssl, python3,
# Docker con Compose y la clave en OPENROUTER_API_KEY. Hace tres
# peticiones a un modelo gratuito y dos de pago al de embeddings (la
# ingesta y la pregunta), por el registro.py del capítulo 19, que corta
# cualquier otro modelo de pago. Con Docker Engine en Linux, el
# contenedor no alcanza el 127.0.0.1 de la máquina: registro.py escucha
# en la dirección de la red bridge y catalogo la conoce como
# host.docker.internal.
#
# Trabaja en .prueba/introduccion desde ejemplos/cap19/catalogo del
# commit REF (HEAD), con el proyecto de Compose catalogo-intro y la
# imagen catalogo:intro, y lo borra todo al terminar.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=$REPO/.prueba/introduccion
SALIDAS=$CARPETA/salidas
REF=${REF:-HEAD}
PUERTO=${PUERTO:-18091}
PUERTO_REGISTRO=${PUERTO_REGISTRO:-18561}
: "${OPENROUTER_API_KEY:?falta OPENROUTER_API_KEY}"

rm -rf "$OBRA" "$SALIDAS"
mkdir -p "$OBRA" "$SALIDAS"
git -C "$REPO" archive "$REF" ejemplos/cap19/catalogo ejemplos/documentos \
  | tar -x -C "$OBRA"
mv "$OBRA/ejemplos/documentos" "$OBRA/documentos"
mkdir -p "$OBRA/cap19"
mv "$OBRA/ejemplos/cap19/catalogo" "$OBRA/cap19/catalogo"

contexto=$(docker context show)
if [[ $contexto == colima* || $(uname -s) == Darwin ]]; then
  escucha=127.0.0.1
  huesped=
else
  escucha=$(docker network inspect bridge \
    -f '{{(index .IPAM.Config 0).Gateway}}')
  huesped=$'    extra_hosts:\n      - "host.docker.internal:host-gateway"\n'
fi
sed "s/((\"127.0.0.1\", PUERTO)/((\"$escucha\", PUERTO)/" \
  "$REPO/ejemplos/cap19/registro.py" > "$OBRA/registro.py"
printf 'services:\n  catalogo:\n    image: catalogo:intro\n%s' \
  "$huesped" > "$OBRA/intro.yaml"

compose() {
  docker compose -p catalogo-intro -f compose.yaml -f "$OBRA/intro.yaml" "$@"
}

# paso <nombre> <orden tal como la enseña el texto>
numero=0
paso() {
  numero=$((numero + 1))
  local fichero
  fichero=$SALIDAS/$(printf '%02d' "$numero")-$1.txt
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $2"
    echo
    bash -c "$2" 2>&1
  } > "$fichero"
  sed -i.bak -e "s|$OBRA|…|g" -e "s|$HOME|~|g" "$fichero"
  rm "$fichero.bak"
  echo "$fichero"
}

limpiar() {
  (cd "$OBRA/cap19/catalogo" && compose down -v) > /dev/null 2>&1 || true
  docker image rm catalogo:intro > /dev/null 2>&1 || true
  kill "${registro_pid:-}" 2> /dev/null || true
}
trap limpiar EXIT

python3 "$OBRA/registro.py" "$PUERTO_REGISTRO" "$SALIDAS/registro.jsonl" \
  > "$OBRA/registro.log" 2>&1 &
registro_pid=$!

cd "$OBRA/cap19/catalogo"
paso maquina 'uname -sm; docker version --format "{{.Server.Version}}"'
paso verify 'env -u OPENROUTER_API_KEY ./mvnw --batch-mode \
  --no-transfer-progress verify > ../verify.log
  grep -E "Tests run: [0-9]+, F|BUILD" ../verify.log | tail -2'

DB_PASSWORD=$(openssl rand -hex 16)
export DB_PASSWORD PUERTO
export PROVEEDOR_URL=http://host.docker.internal:$PUERTO_REGISTRO/api/v1
compose build catalogo > "$OBRA/build.log" 2>&1
compose up -d --wait > "$OBRA/up.log" 2>&1

base=localhost:$PUERTO
paso pregunta "curl -s -G $base/asistente/documentos \
--data-urlencode 'pregunta=¿El teclado KM-87 funciona por Bluetooth?' | jq"
paso alta "{ echo 'Da de alta la webcam de este correo si no existe ya:'
echo; cat ../../documentos/correos/01-webcam.txt; } |
curl -s $base/asistente/peticiones \
-H 'Content-Type: text/plain;charset=UTF-8' \
-H 'X-Usuario: lucia.ferrer' --data-binary @- | jq"
id=$(sed -n 's/.*"id": "\([0-9a-f-]\{36\}\)".*/\1/p' "$SALIDAS"/*-alta.txt)
paso confirmar "curl -s -X POST $base/asistente/confirmaciones/$id \
-H 'Content-Type: application/json' -d '{\"decision\": \"confirmar\"}' | jq"
paso productos "curl -s $base/productos | jq"

cd "$REPO"
paso guiones 'python3 ejemplos/introduccion/coste.py'
paso clave 'curl -s https://openrouter.ai/api/v1/key \
  -H "Authorization: Bearer $OPENROUTER_API_KEY" |
  jq ".data | {usage, limit, limit_remaining}"'

if grep -rqF "$OPENROUTER_API_KEY" "$SALIDAS"; then
  rm -rf "$SALIDAS"
  echo "La clave estaba en una salida: borradas todas." >&2
  exit 1
fi
limpiar
rm -rf "$OBRA"
