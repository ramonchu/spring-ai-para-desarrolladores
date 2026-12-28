#!/usr/bin/env bash
# ejemplos/apendice-b/ejecutar.sh — comprueba la chuleta del apéndice B:
# ejecuta sus fragmentos de Java (ChuletaTest), contrasta lo impreso con
# los proyectos y los jar (comprobar.py), ejecuta su SQL, con la orden de
# psql impresa, y pasa, una a una y en el orden del texto, las órdenes de
# Maven, Compose, curl y «Al terminar», sacadas del propio
# apendice-b-chuleta.md. Las asignaciones (ALTA, con la respuesta de la
# petición que propone un alta, e ID) se evalúan en el propio guion, que
# las pasa a las órdenes siguientes. Por último, el cliente MCP del capítulo 15 con las
# propiedades de cliente impresas, sin CATALOGO_URL.
#
# No llama a ningún modelo: chat y embeddings van a Proveedor.java, un
# proveedor falso en la dirección de la red de Docker (PUERTO_FALSO, 18941),
# con una clave falsa. La única orden con la clave real es la de
# /api/v1/key, que solo lee, y si OPENROUTER_API_KEY está en el entorno;
# sin ella se salta.
#
# ./mvnw verify va sin la clave ni las variables del proveedor, como en el
# capítulo 19. Las de -Dgroups=modelo y -Dgroups=evaluacion llaman al
# proveedor falso, así que las pruebas que miran lo que responde el modelo
# fallan: aquí solo se comprueba que la orden selecciona y ejecuta las
# pruebas; con un modelo real, las salidas de los capítulos 3 a 19.
#
# Necesita Java 25, git, curl, jq, python3, openssl, Docker con
# Compose y Buildx, y red la primera vez. catalogo usa el puerto 8080 y
# asistente-mcp el 8081, que tienen que estar libres. Se para si ya hay
# contenedores o volúmenes de los proyectos de Compose catalogo o
# catalogo-desarrollo, o la imagen catalogo:0.5, porque los borra al
# terminar.
#
# Trabaja en OBRA (.prueba/apendice-b, que se borra y se crea de nuevo) con
# copias de ejemplos/cap19/catalogo, ejemplos/cap15/asistente-mcp y
# ejemplos/documentos del commit REF (HEAD). La chuleta, Chuleta.java y el
# resto son los del árbol de trabajo. Cada paso queda en salidas/.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${REPO:?}/.prueba/apendice-b
SALIDAS=${CARPETA:?}/salidas
REF=${REF:-HEAD}
PUERTO_FALSO=${PUERTO_FALSO:-18941}
DIRECCION=${DIRECCION:-$(docker network inspect bridge \
  -f '{{(index .IPAM.Config 0).Gateway}}')}
MD=$REPO/apendice-b-chuleta.md
CLAVE_REAL=${OPENROUTER_API_KEY:-}

for p in catalogo catalogo-desarrollo; do
  if [[ -n $(docker ps -aq --filter "label=com.docker.compose.project=$p")$(
      docker volume ls -q --filter "label=com.docker.compose.project=$p") ]]
  then
    echo "Ya hay contenedores o volúmenes del proyecto $p." >&2
    exit 1
  fi
done
if docker image inspect catalogo:0.5 > /dev/null 2>&1; then
  echo "Ya existe la imagen catalogo:0.5." >&2
  exit 1
fi

export OPENROUTER_API_KEY=clave-falsa
export PROVEEDOR_URL=http://$DIRECCION:$PUERTO_FALSO/v1
export MODELO_CHAT=modelo-de-prueba
export MODELO_EMBEDDINGS=falso
export DB_PASSWORD=$(openssl rand -hex 12)

rm -rf "${OBRA:?}" "${SALIDAS:?}"
PROYECTO=$OBRA/cap/catalogo
CLIENTE=$OBRA/cap/asistente-mcp
PRUEBAS=$PROYECTO/src/test/java
mkdir -p "$PROYECTO" "$CLIENTE" "$OBRA/documentos" "$SALIDAS"
git -C "$REPO" archive "$REF:ejemplos/cap19/catalogo" | tar -x -C "$PROYECTO"
git -C "$REPO" archive "$REF:ejemplos/cap15/asistente-mcp" |
  tar -x -C "$CLIENTE"
git -C "$REPO" archive "$REF:ejemplos/documentos" |
  tar -x -C "$OBRA/documentos"

recorta() { sed -e "s|$OBRA|…|g" -e "s|$HOME|~|g" -e "s|$USER|…|g"; }
cabecera() {
  echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
  echo "Orden: $1"
  echo
}
falso= app= mcp=
limpiar() {
  [[ -n $app ]] && kill -- -"$app" 2> /dev/null || true
  [[ -n $mcp ]] && kill -- -"$mcp" 2> /dev/null || true
  [[ -n $falso ]] && kill "$falso" 2> /dev/null || true
  if [[ -d $PROYECTO ]]; then
    (cd "$PROYECTO" && docker compose down -v &&
      docker compose -f compose-desarrollo.yaml down -v) > /dev/null 2>&1 ||
      true
    docker image rm catalogo:0.5 > /dev/null 2>&1 || true
  fi
}
trap limpiar EXIT

# 1. Los fragmentos de Java
cp "$CARPETA"/{Chuleta,ChuletaTest}.java \
  "$PRUEBAS/com/ejemplo/catalogo/asistente/"
cp "$CARPETA/Proveedor.java" "$PRUEBAS/"
cd "$PROYECTO"
ORDEN='./mvnw -B test -Dtest=ChuletaTest'
{
  cabecera "$ORDEN (con Chuleta.java, ChuletaTest.java y Proveedor.java)"
  $ORDEN --no-transfer-progress > "$OBRA/chuleta.log" 2>&1 || true
  grep -E '^CHULETA|Producto 3 para|Tests run: [0-9]+, F|BUILD' \
    "$OBRA/chuleta.log" | sed -E 's/^.* (Producto 3 para)/… \1/'
} | recorta > "$SALIDAS/01-chuleta-test.txt"
grep -q 'BUILD SUCCESS' "$SALIDAS/01-chuleta-test.txt"
rm "${PRUEBAS:?}"/com/ejemplo/catalogo/asistente/{Chuleta,ChuletaTest}.java \
  "${PRUEBAS:?}/Proveedor.java"
rm -rf "${PROYECTO:?}/target" "${PROYECTO:?}/salidas"

# 2. Lo impreso frente a los proyectos, los jar y lo ejecutado
{
  cabecera "python3 comprobar.py apendice-b-chuleta.md <repo> \
salidas/01-chuleta-test.txt"
  python3 "$CARPETA/comprobar.py" "$MD" "$REPO" \
    "$SALIDAS/01-chuleta-test.txt"
} > "$SALIDAS/02-comprobar.txt" || { cat "$SALIDAS/02-comprobar.txt"; exit 1; }

# 3. Las órdenes, sacadas del texto
java "$CARPETA/Proveedor.java" "$DIRECCION" "$PUERTO_FALSO" \
  > "$OBRA/proveedor.log" 2>&1 &
falso=$!
python3 - "$MD" "$OBRA" <<'PY'
import pathlib, re, subprocess, sys
md = pathlib.Path(sys.argv[1]).read_text()
for nombre, titulo in [("maven", "Maven"), ("compose", "Compose"),
                       ("curl", "curl"), ("fin", "Al terminar")]:
    bloque = re.search(rf"^### {titulo}\n\n```bash\n(.*?)^```$", md,
                       re.M | re.S).group(1)
    ordenes, actual = [], []
    for linea in bloque.splitlines():
        if not actual and (not linea.strip() or linea.startswith("#")):
            continue
        actual.append(linea)
        # La orden acaba cuando bash la da por completa.
        if not linea.endswith("\\") and subprocess.run(
                ["bash", "-n", "-c", "\n".join(actual)],
                capture_output=True).returncode == 0:
            ordenes.append("\n".join(actual))
            actual = []
    assert not actual, actual
    carpeta = pathlib.Path(sys.argv[2], "ordenes", nombre)
    carpeta.mkdir(parents=True)
    for i, orden in enumerate(ordenes, 1):
        (carpeta / f"{i:02}").write_text(orden + "\n")
PY

# corre <fichero de salida> <orden>: la ejecuta y anota el resultado
corre() {
  local estado=0
  bash -o pipefail -c "$2" > "$OBRA/orden.log" 2>&1 || estado=$?
  {
    echo '--- Orden:'
    echo "$2"
    echo "--- Sale con $estado. Salida (recortada):"
    grep -E 'Tests run: [0-9]+, F|BUILD ' "$OBRA/orden.log" | tail -4 ||
      head -c 500 "$OBRA/orden.log"
    echo
  } | recorta >> "$SALIDAS/$1"
}

# arranca <fichero de salida> <orden spring-boot:run>: espera y la para
arranca() {
  setsid bash -c "$2" > "$OBRA/app.log" 2>&1 &
  app=$!
  local estado='no ha arrancado'
  for _ in $(seq 180); do
    if grep -q 'Started CatalogoApplication' "$OBRA/app.log"; then
      estado=arranca
      sleep 8
      break
    fi
    # Con el perfil ingesta no hay «Started»: termina sola.
    if grep -q 'BUILD SUCCESS' "$OBRA/app.log"; then
      estado='arranca y termina'
      break
    fi
    grep -qE 'APPLICATION FAILED|BUILD FAILURE' "$OBRA/app.log" && break
    sleep 1
  done
  kill -- -"$app" 2> /dev/null || true
  wait "$app" 2> /dev/null || true
  app=
  sleep 3
  {
    echo '--- Orden:'
    echo "$2"
    echo "--- La aplicación $estado:"
    grep -E 'Started Catalogo|profile is active|CONDITIONS EVALUATION|ERROR|BUILD ' \
      "$OBRA/app.log" | cut -c 1-160 | head -4 || true
    echo
  } | recorta >> "$SALIDAS/$1"
  [[ $estado == arranca* ]]
}

cabecera "las de «### Maven»; verify sin clave y las demás con el \
proveedor falso, con el que fallan las pruebas que miran la respuesta" \
  > "$SALIDAS/03-maven.txt"
for f in "$OBRA"/ordenes/maven/*; do
  orden=$(cat "$f")
  echo "maven: $orden"
  case $orden in
    *spring-boot:run*) arranca 03-maven.txt "$orden" ;;
    *-Dgroups=*)
      # Sin el semáforo de 20 llamadas por minuto, que no hace falta aquí.
      ASISTENTE_MODELO_PETICIONES_POR_MINUTO=0 corre 03-maven.txt "$orden" ;;
    './mvnw verify')
      # Como en el capítulo 19: sin la clave ni el resto de variables.
      corre 03-maven.txt "env -u OPENROUTER_API_KEY -u PROVEEDOR_URL \
-u MODELO_CHAT -u MODELO_EMBEDDINGS $orden" ;;
    *) corre 03-maven.txt "$orden" ;;
  esac
done

# 4. Compose de desarrollo, con el SQL dentro, y Compose de despliegue
sql() {
  python3 - "$MD" "$1" <<'PY'
import pathlib, re, sys
md = pathlib.Path(sys.argv[1]).read_text()
print(re.findall(r"^```sql\n(.*?)^```$", md, re.M | re.S)[int(sys.argv[2])])
PY
}
pg() {
  docker compose -f compose-desarrollo.yaml exec -T db psql -U catalogo \
    -v ON_ERROR_STOP=1 "$@"
}
pruebas_sql() {
  cabecera "los dos bloques de sql, con psql en la base de desarrollo: el \
primero en una base vacía, «chuleta»; las consultas, en catalogo, con el \
vector de la pregunta del proveedor falso"
  pg -c 'CREATE DATABASE chuleta'
  sql 0 | pg -d chuleta -f -
  local vector
  vector=$(curl -s "$PROVEEDOR_URL/embeddings" -d '{"input": ["x"]}' |
    jq -c '.data[0].embedding')
  # Dos filas con ese mismo vector, para que las consultas devuelvan algo.
  pg -v pregunta="$vector" -f - <<'SQL'
INSERT INTO vector_store (id, content, metadata, embedding) VALUES
  (gen_random_uuid(), 'La pila del ratón dura 12 meses', '{}', :'pregunta'),
  (gen_random_uuid(), 'La garantía es de tres años', '{}', :'pregunta');
SQL
  # La orden impresa en la sección de SQL, con sus dos ficheros.
  sql 1 > consultas.sql
  echo "$vector" > pregunta.txt
  local orden
  orden=$(python3 - "$MD" <<'PY'
import pathlib, re, sys
md = pathlib.Path(sys.argv[1]).read_text()
seccion = md.split("\n## SQL de pgvector")[1].split("\n## ")[0]
print(re.search(r"^```bash\n(.*?)^```$", seccion, re.M | re.S).group(1))
PY
)
  echo "$orden"
  bash -o pipefail -c "$orden" | cut -c 1-100
  rm consultas.sql pregunta.txt
  pg -c "SELECT '[1,2]'::vector <=> '[2,4]' AS coseno,
    '[1,2]'::vector <-> '[2,4]' AS l2, '[1,2]'::vector <#> '[2,4]' AS interno"
  pg -c 'DROP DATABASE chuleta'
}

cabecera "las de «### Compose»; exec db psql, con -T y una consulta, porque \
el guion no tiene terminal" > "$SALIDAS/04-compose.txt"
for f in "$OBRA"/ordenes/compose/*; do
  orden=$(cat "$f")
  echo "compose: $orden"
  case $orden in
    *'exec db psql'*)
      corre 04-compose.txt "${orden/exec db/exec -T db} -c 'SELECT count(*) \
FROM producto'"
      pruebas_sql > "$SALIDAS/05-sql.txt" 2>&1 ;;
    *) corre 04-compose.txt "$orden" ;;
  esac
done

# 5. curl, contra la aplicación que ha dejado Compose
export ALTA= ID=
cabecera "las de «### curl», contra docker compose up; \$ALTA, la respuesta \
de la petición del alta, e \$ID, el id que sale de ella" > "$SALIDAS/06-curl.txt"
corre_curl() {
  local estado=0
  # -w añade el código HTTP de cada respuesta, para anotarlo.
  local w="-w '%{stderr}HTTP %{http_code}'"
  local con="${1/curl /curl $w }"
  bash -o pipefail -c "$con" > "$OBRA/orden.log" 2> "$OBRA/codigo.log" ||
    estado=$?
  local http
  http=$(cat "$OBRA/codigo.log")
  {
    echo '--- Orden:'
    echo "$1"
    echo "--- Sale con $estado${http:+, $http}. Salida (recortada):"
    head -c 300 "$OBRA/orden.log"
    echo
    echo
  } | recorta >> "$SALIDAS/06-curl.txt"
}
for f in "$OBRA"/ordenes/curl/*; do
  orden=$(cat "$f")
  case $orden in
    *openrouter.ai*)
      if [[ -n $CLAVE_REAL ]]; then
        OPENROUTER_API_KEY=$CLAVE_REAL corre_curl "$orden"
      else
        echo "Sin OPENROUTER_API_KEY: se salta la de /api/v1/key." \
          >> "$SALIDAS/06-curl.txt"
      fi ;;
    ALTA=*)
      # La asignación, en este shell, con el código HTTP de su curl aparte.
      w="-w '%{stderr}HTTP %{http_code}'"
      eval "${orden/curl /curl $w }" 2> "$OBRA/codigo.log"
      export ALTA
      {
        echo '--- Orden:'
        echo "$orden"
        echo "--- $(cat "$OBRA/codigo.log"). En ALTA (recortada):"
        head -c 300 <<< "$ALTA"
        echo
        echo
      } | recorta >> "$SALIDAS/06-curl.txt" ;;
    ID=*)
      eval "$orden"
      export ID
      printf -- '--- Orden:\n%s\n--- ID=%s\n\n' "$orden" "$ID" \
        >> "$SALIDAS/06-curl.txt"
      [[ -n $ID ]] ;;
    *) corre_curl "$orden" ;;
  esac
done

# 6. El cliente MCP del 15 con las propiedades de cliente impresas
propiedades=$CLIENTE/src/main/resources/application.properties
# Las de cliente, con la continuación de línea si la tienen: fuera las del
# proyecto y dentro las impresas en el apéndice.
cliente_mcp() {
  awk '/^spring\.ai\.mcp\.client/ {p = 1}
       p {print; if (!/\\$/) p = 0}' "$1"
}
grep -v '^spring\.ai\.mcp\.client' "$propiedades" > "$OBRA/cliente.properties"
cliente_mcp "$MD" >> "$OBRA/cliente.properties"
cp "$OBRA/cliente.properties" "$propiedades"
cd "$CLIENTE"
env -u CATALOGO_URL setsid ./mvnw -B --no-transfer-progress \
  spring-boot:run > "$OBRA/mcp.log" 2>&1 &
mcp=$!
for _ in $(seq 180); do
  grep -qE 'Started |BUILD FAILURE' "$OBRA/mcp.log" && break
  sleep 1
done
{
  cabecera "asistente-mcp (cap. 15) con las propiedades de cliente del texto \
y sin CATALOGO_URL; curl localhost:8081/preguntas"
  cliente_mcp src/main/resources/application.properties
  echo
  curl -s localhost:8081/preguntas -H 'Content-Type: text/plain' \
    -d '¿Qué cuesta menos de 50 euros?' | jq
} > "$SALIDAS/07-cliente-mcp.txt"
kill -- -"$mcp" 2> /dev/null || true
wait "$mcp" 2> /dev/null || true
mcp=

cd "$PROYECTO"
for f in "$OBRA"/ordenes/fin/*; do
  corre 04-compose.txt "$(cat "$f")"
done
limpiar
trap - EXIT
if [[ -n $CLAVE_REAL ]] && grep -rqF "$CLAVE_REAL" "$SALIDAS"; then
  rm -rf "${SALIDAS:?}"
  echo "La clave estaba en las salidas: borradas." >&2
  exit 1
fi
echo "Hecho: $SALIDAS"
