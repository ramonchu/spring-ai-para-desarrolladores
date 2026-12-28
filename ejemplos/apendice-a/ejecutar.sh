#!/usr/bin/env bash
# ejemplos/apendice-a/ejecutar.sh — los errores y las migraciones del
# apéndice A, en el orden del texto. No llama a ningún modelo: no necesita
# clave ni gasta nada. Las dos peticiones de chat van a ProveedorFalso.java,
# en 127.0.0.1.
#
# Necesita Java 25 (Temurin 25.0.5.1+2), git, curl, jq,
# unzip, python3, Docker (para la prueba con Testcontainers) y red la
# primera vez: ia1/ se compila también contra Spring AI 1.1.0 y 1.1.8, que
# no están entre las dependencias del libro, y
# spring-boot-properties-migrator tampoco.
#
# Trabaja en OBRA (por defecto .prueba/apendice-a, que se borra y se crea
# de nuevo) con copias de ejemplos/cap02/catalogo y ejemplos/cap19/catalogo
# del commit REF (HEAD), y no escribe en ninguno de los dos:
#   boot3/   la clase y la prueba como las escribiría un proyecto de
#            Spring Boot 3; no compilan o no arrancan
#   boot4/   las mismas, migradas
#   ia1/     un asistente escrito para Spring AI 1.x
#   ia2/     el mismo, migrado a la 2.1.1
# Las aplicaciones arrancan desde su jar, salvo la del experimento de
# modelo-antiguo, que arranca con la orden del texto, ./mvnw
# spring-boot:run; en PUERTO (18099). El proveedor falso escucha en
# PUERTO_FALSO (18098).
#
# Cada paso queda en salidas/NN-nombre.txt con la fecha, la orden y la
# salida real. Las rutas de OBRA se cambian por «…» y la carpeta personal
# por «~».
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/apendice-a}
SALIDAS=$CARPETA/salidas
REF=${REF:-HEAD}
PUERTO=${PUERTO:-18099}
PUERTO_FALSO=${PUERTO_FALSO:-18098}
unset OPENROUTER_API_KEY MODELO_CHAT MODELO_EMBEDDINGS PROVEEDOR_URL

MVN='./mvnw -B --no-transfer-progress'

rm -rf "$OBRA" "$SALIDAS"
mkdir -p "$OBRA" "$SALIDAS"

# copia <capNN> <nombre>: el catalogo de ese capítulo, en OBRA/<nombre>
copia() {
  rm -rf "$OBRA/$2" "$OBRA/tmp"
  mkdir -p "$OBRA/tmp"
  git -C "$REPO" archive "$REF" "ejemplos/$1/catalogo" | tar -x -C "$OBRA/tmp"
  mv "$OBRA/tmp/ejemplos/$1/catalogo" "$OBRA/$2"
  rm -rf "$OBRA/tmp"
}

numero=0
# paso <nombre> <orden>: la ejecuta en el directorio actual y la guarda
paso() {
  numero=$((numero + 1))
  local fichero
  fichero=$SALIDAS/$(printf '%02d' "$numero")-$1.txt
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: $2"
    echo
    bash -c "$2" 2>&1 || true
  } | sed -e "s|$OBRA|…|g" -e "s|$HOME|~|g" > "$fichero"
  fichero_paso=$fichero
  echo "$fichero"
}

pid=
# arrancar <registro> [VARIABLE=valor…]: el jar ya empaquetado
arrancar() {
  local registro=$1
  shift
  env "$@" java -jar target/catalogo-0.0.1-SNAPSHOT.jar \
    --server.port="$PUERTO" > "$registro" 2>&1 &
  pid=$!
  for _ in $(seq 60); do
    grep -qE 'Started CatalogoApplication|APPLICATION FAILED' "$registro" \
      && return 0
    sleep 1
  done
  echo "catalogo no ha arrancado: $registro" >&2
  return 1
}
parar() {
  if [[ -n $pid ]]; then
    kill "$pid" 2> /dev/null || true
    wait "$pid" 2> /dev/null || true
    pid=
  fi
}
falso_pid=
mvn_pid=
limpiar() {
  parar
  [[ -n $mvn_pid ]] && kill -- -"$mvn_pid" 2> /dev/null || true
  [[ -n $falso_pid ]] && kill "$falso_pid" 2> /dev/null || true
}
trap limpiar EXIT

empaquetar() {
  ./mvnw -B -q --no-transfer-progress -DskipTests clean package
}

# 1. Flyway sin su starter: arranca, y falla con la primera consulta
copia cap02 flyway
cd "$OBRA/flyway"
python3 - <<'PY'
pom = open("pom.xml").read()
starter = """<groupId>org.springframework.boot</groupId>
			<artifactId>spring-boot-starter-flyway</artifactId>"""
core = """<groupId>org.flywaydb</groupId>
			<artifactId>flyway-core</artifactId>"""
assert starter in pom
open("pom.xml", "w").write(pom.replace(starter, core))
PY
paso flyway-verify "$MVN verify > ../flyway-verify.log 2>&1
  grep -E 'Tests run: [0-9]+, F|BUILD' ../flyway-verify.log | tail -2"
empaquetar
arrancar ../flyway.log
paso flyway-productos "curl -s localhost:$PUERTO/productos"
parar
paso flyway-registro \
  "grep -E 'Started|Flyway|Table \"PRODUCTO\"' ../flyway.log | head -3"

# 2. El código final con Java 21
copia cap19 java21
cd "$OBRA/java21"
paso java21 "$MVN clean test-compile -Djava.version=21 > ../java21.log
  grep -E 'release 21|ERROR.*ScopedValue|BUILD' ../java21.log | head -8"

# 3. Jackson 2 compila y no arranca
copia cap02 jackson
cd "$OBRA/jackson"
cp "$CARPETA/boot3/ExportadorProductos.java" \
  src/main/java/com/ejemplo/catalogo/
empaquetar
arrancar ../jackson.log
parar
paso jackson-arranque \
  "sed -n '/APPLICATION FAILED/,/in your configuration/p' ../jackson.log"
paso jackson-arbol "./mvnw -B -q --no-transfer-progress dependency:tree \
  -Dincludes='*jackson*:jackson-databind' -DoutputFile=../arbol.txt
  cat ../arbol.txt"
cp "$CARPETA/boot4/ExportadorProductos.java" \
  src/main/java/com/ejemplo/catalogo/
paso jackson-migrado "$MVN verify > ../jackson-migrado.log 2>&1
  grep -E 'Tests run: [0-9]+, F|BUILD' ../jackson-migrado.log | tail -2"

# 4. Las pruebas de Spring Boot 3, y migradas
copia cap19 pruebas
cd "$OBRA/pruebas"
cp "$CARPETA/boot3/ProductoBoot3Test.java" src/test/java/com/ejemplo/catalogo/
paso pruebas-boot3 "$MVN test-compile > ../boot3.log
  grep -E '^\[ERROR\] /|symbol:|BUILD' ../boot3.log | head -12"
rm src/test/java/com/ejemplo/catalogo/ProductoBoot3Test.java
cp "$CARPETA/boot4/ProductoBoot4Test.java" \
  "$CARPETA/boot4/ProductoHttpTest.java" src/test/java/com/ejemplo/catalogo/
paso pruebas-boot4 "$MVN test -Dtest='Producto*Test' > ../boot4.log 2>&1
  grep -E 'Tests run: [0-9]+, F|BUILD' ../boot4.log | tail -2"

# 5. Spring AI 1.x: compila con la 1.1.0 y no con la 1.1.8 ni la 2.1.1
for v in ia1 ia2; do
  cp -R "$CARPETA/$v" "$OBRA/$v"
  cp -R "$OBRA/pruebas/mvnw" "$OBRA/pruebas/.mvn" "$OBRA/$v/"
done
cd "$OBRA/ia1"
paso ia1-con-1x "$MVN clean compile > ../ia1-1x.log
  grep -E 'BUILD|WARNING|ERROR' ../ia1-1x.log"
paso ia1-con-118 "$MVN clean compile -Dspring-ai.version=1.1.8 > ../ia1-118.log
  sed -n '/COMPILATION/,/BUILD FAILURE/p' ../ia1-118.log"
paso ia1-con-2x "$MVN clean compile -Dspring-ai.version=2.1.1 > ../ia1-2x.log
  sed -n '/COMPILATION/,/BUILD FAILURE/p' ../ia1-2x.log"
cd "$OBRA/ia2"
paso ia2-compila "$MVN clean compile dependency:build-classpath \
  -Dmdep.outputFile=cp.txt > ../ia2.log
  grep -E 'WARNING|ERROR|BUILD' ../ia2.log"
paso ia2-turnos 'java -Dslf4j.internal.verbosity=ERROR \
  -cp "target/classes:$(cat cp.txt)" com.ejemplo.antiguo.Comprobar'

# 6. Las propiedades obsoletas: siguen ligando, y ganan a las nuevas
JAR=~/.m2/repository/org/springframework/ai
JAR=$JAR/spring-ai-autoconfigure-model-openai/2.1.1
JAR=$JAR/spring-ai-autoconfigure-model-openai-2.1.1.jar
paso obsoletas "unzip -p $JAR META-INF/spring-configuration-metadata.json |
  jq -r '.properties[] | select(.deprecation.replacement)
    | select(.name | test(\"openai\\\\.(chat|embedding)\\\\.options\\\\.\"))
    | \"\\(.name) -> \\(.deprecation.replacement)\"' |
  grep -E '(model|temperature|seed|timeout|dimensions) ->'"

copia cap02 propiedades
cd "$OBRA/propiedades"
echo 'spring.ai.openai.chat.options.model=modelo-antiguo' \
  >> src/main/resources/application.properties
java "$CARPETA/ProveedorFalso.java" "$PUERTO_FALSO" > ../falso.log 2>&1 &
falso_pid=$!
variables=(MODELO_CHAT=modelo-nuevo
  OPENROUTER_API_KEY=clave-falsa
  PROVEEDOR_URL=http://127.0.0.1:$PUERTO_FALSO/v1)
# Este, con la orden del texto, ./mvnw spring-boot:run; el puerto, por
# SERVER_PORT. Con set -m va en su propio grupo de procesos, para pararlo
# entero (macOS no trae setsid).
set -m
env "${variables[@]}" SERVER_PORT="$PUERTO" ./mvnw -B \
  --no-transfer-progress spring-boot:run > ../propiedades.log 2>&1 &
mvn_pid=$!
set +m
for _ in $(seq 180); do
  grep -qE 'Started CatalogoApplication|BUILD FAILURE' ../propiedades.log &&
    break
  sleep 1
done
curl -s -G "localhost:$PUERTO/asistente/pregunta" \
  --data-urlencode 'texto=hola' > /dev/null
kill -- -"$mvn_pid" 2> /dev/null || true
wait "$mvn_pid" 2> /dev/null || true
mvn_pid=
sleep 3
paso modelo-enviado 'cat ../falso.log'
paso avisos-arranque \
  "grep -E ' WARN |options\.model' ../propiedades.log"

# la línea heredada, antes de chat.model en lugar de al final
propiedades=src/main/resources/application.properties
cp "$propiedades" ../application.properties.orig
{ echo 'spring.ai.openai.chat.options.model=modelo-antiguo'
  grep -v 'chat\.options\.model' ../application.properties.orig
} > "$propiedades"
empaquetar
arrancar ../propiedades-antes.log "${variables[@]}"
curl -s -G "localhost:$PUERTO/asistente/pregunta" \
  --data-urlencode 'texto=hola' > /dev/null
parar
paso modelo-enviado-antes \
  "head -1 $propiedades
  tail -1 ../falso.log"
cp ../application.properties.orig "$propiedades"
python3 - <<'PY'
pom = open("pom.xml").read()
prueba = """		<dependency>
			<groupId>org.springframework.boot</groupId>
			<artifactId>spring-boot-starter-webmvc-test</artifactId>"""
migrador = """		<dependency>
			<groupId>org.springframework.boot</groupId>
			<artifactId>spring-boot-properties-migrator</artifactId>
			<scope>runtime</scope>
		</dependency>
"""
assert prueba in pom
open("pom.xml", "w").write(pom.replace(prueba, migrador + prueba))
PY
empaquetar
arrancar ../migrador.log "${variables[@]}"
# El migrador avisa con la aplicación lista, justo después de «Started»:
# antes de pararla, se espera a que el aviso esté escrito entero.
for _ in $(seq 30); do
  grep -q 'use the new keys' ../migrador.log && break
  sleep 1
done
parar
paso migrador \
  "sed -n '/renamed was found/,/use the new keys/p' ../migrador.log"
grep -q 'chat.options.model' "$fichero_paso" ||
  { echo "El migrador no ha escrito el aviso." >&2; exit 1; }

limpiar
trap - EXIT
echo "Hecho: $SALIDAS"
