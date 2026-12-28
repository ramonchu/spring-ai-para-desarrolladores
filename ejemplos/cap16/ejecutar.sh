#!/usr/bin/env bash
# ejemplos/cap16/ejecutar.sh — los pasos del capítulo 16 en el orden del
# texto: lo que se comprueba sin juez (DocumentosService con contestar, que
# devuelve la respuesta y lo recuperado sin lanzar CitaNoRecuperada;
# Comprobaciones, en las pruebas; el error provocado de una prueba que
# compara el texto exacto de una respuesta, RespuestaExactaTest, ejecutada
# hasta que falla, seis veces como mucho); un juego de casos (casos.json,
# hecho con jq desde correos/esperadas.json, preguntas.json y
# peticiones.json; el filtro de Surefire con las dos etiquetas fuera;
# Cap16Test, sin red; EvaluacionTest con InformeEvaluacion y TextoDelJuez,
# y la primera ejecución con -Dgroups=evaluacion, guardada como línea
# base); el modelo como juez (los prompts y las firmas de los evaluadores,
# sacados del jar con javap, y JuezTest: cuatro respuestas escritas a mano
# y la del modelo, juzgadas con RelevancyEvaluator y FactCheckingEvaluator
# por el segundo modelo y con RelevancyEvaluator por el del libro, la misma
# respuesta juzgada cinco veces y dos parejas de respuestas comparadas en
# los dos órdenes); comparar ejecuciones (otra ejecución entera sin cambiar
# nada, comparada con la línea base, caso a caso y en el texto de las
# treinta respuestas, y el cambio de una línea de
# prompts/extraer-ficha.st del 15, con ./mvnw verify y con la familia de
# fichas sola, -Dtest='EvaluacionTest#fichas'); qué corre y cuándo (el
# trabajo pruebas de .github/workflows/catalogo.yaml de
# ejemplos/partida-docker-kubernetes/catalogo, la partida de Docker y
# Kubernetes, ejecutado en una copia limpia sin clave, y la familia de fichas en esa
# misma copia sin clave); lo que decides (dos ejemplos en el prompt de
# extracción, medidos con la familia de fichas); lo que ha costado.
#
# Necesita Java 25 (Temurin 25.0.5.1+2, también en
# JAVA_HOME si está definida, porque es la que usa ./mvnw), git, curl, jq,
# python3, rsync, javap y Docker (el contexto activo; con colima, el
# suyo), red y la clave de la API en OPENROUTER_API_KEY. Los dos
# modelos de chat, nvidia/nemotron-3.5-super-vl:free (el del libro) y
# particle-ai/particle-1:free (el juez), son gratuitos y cuentan en el
# límite diario de peticiones (unas 220 en este guion: dos ejecuciones
# enteras de la evaluación, de unas 90 cada una, dos de la familia de
# fichas, JuezTest y RespuestaExactaTest; los 429 del juez, que se
# reintentan hasta diez veces, son aparte: salidas/NN-coste.txt da las
# que vio registro.py, y clave-antes y clave-despues, cuántas contó
# /api/v1/key) y en el de 20 por minuto. Antes de la primera, el guion lee en /api/v1/key las que
# quedan hoy y se para si son menos de CUPO (por defecto 300). El de
# embeddings, intfloat/multilingual-e5-large, es de pago: lo llaman la
# ingesta de cada ejecución con preguntas (33 fragmentos) y cada pregunta. La clave no se escribe en ningún fichero: al
# terminar, el guion la busca en salidas/ e informes/ y, si estuviera, las
# borra todas.
#
# Las imágenes fijadas por su huella tienen que estar ya en Docker (con
# docker pull): pgvector/pgvector:1.0.0-pg18@sha256:63e9cea0…
# y testcontainers/ryuk@sha256:7c1a8a9a…. Testcontainers pide
# testcontainers/ryuk:0.14.0 por su etiqueta, y la etiqueta se queda: con
# el almacén de containerd, docker image rm de la etiqueta borra también la
# imagen fijada por su huella (comprobado el 2026-12-24 en el guion del 7).
# El guion dice si apunta a la huella fijada. No mide el tamaño de ninguna
# imagen. No levanta el PostgreSQL de desarrollo ni arranca catalogo: todo
# corre en pruebas, con el PostgreSQL de Testcontainers, que borra Ryuk.
# ~/.testcontainers.properties de esta máquina apaga Ryuk; el guion lo
# enciende (TESTCONTAINERS_RYUK_DISABLED=false), como lo tiene el lector, y
# con colima le da el socket de la máquina virtual
# (TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock) y el del
# contexto de Docker en DOCKER_HOST.
#
# El proyecto se rehace en OBRA (por defecto .prueba/cap16 del
# repositorio, que se borra y se crea de nuevo) desde ejemplos/cap15/catalogo
# del commit REF (por defecto HEAD), sacado con git archive: el estado en
# que lo deja el capítulo 15, no el árbol de trabajo. Va a
# OBRA/cap16/catalogo, y ejemplos/documentos del mismo commit, sin
# hostiles/ ni casos.json, a OBRA/documentos (../../documentos desde
# catalogo); el prompt sin garantía, de ejemplos/cap15/pasos del mismo
# commit. Sobre esa copia aplica los pasos con las órdenes del texto (jq,
# diff, ./mvnw verify) y con los ficheros de pasos/, en este orden:
# catalogo/DocumentosService.java y catalogo/Comprobaciones.java;
# documentos/casos.jq, el programa de jq que hace casos.json, que se quita
# después;
# catalogo/RespuestaExactaTest.java, que se quita después con la respuesta
# que guarda en src/test/resources; catalogo/pom.xml,
# catalogo/Cap16Test.java, catalogo/EvaluacionTest.java,
# catalogo/InformeEvaluacion.java y catalogo/TextoDelJuez.java;
# catalogo/JuezTest.java, que se quita después; el
# extraer-ficha-sin-garantia.st del 15 y otra vez el extraer-ficha.st del
# 15; catalogo/prompts/extraer-ficha-con-ejemplos.st y otra vez el del 15.
# Cada «-sufijo» va con su nombre sin él. No lee ni escribe
# ejemplos/cap16/catalogo ni ejemplos/documentos/casos.json. Al final
# compara OBRA/cap16/catalogo y OBRA/documentos/casos.json con
# ejemplos/cap16/catalogo y ejemplos/documentos/casos.json del commit REF,
# sacados con git archive, y lo guarda en salidas/final-diff.txt; casos.json,
# sin la familia hostiles, que le añade el capítulo 17 (jq 'del(.hostiles)'
# de los dos), para que un REF posterior al 17 compare lo que hace el 16. Si
# hay diferencias, el guion sale con 1; si ejemplos/cap16 todavía no está en
# REF, lo dice y sigue. Con el argumento comparar, solo hace esa comparación
# sobre el OBRA de una ejecución anterior, y añade el resultado al final de
# salidas/terminal.txt.
# Maven no rehace ningún bloqueo de dependencias: todo lo que usa está en
# pom.xml y en ~/.m2.
#
# Las llamadas al proveedor pasan por registro.py, en 127.0.0.1, que las
# reenvía a https://openrouter.ai sin cambiar ruta, cuerpo ni clave, corta
# cualquier modelo que no acabe en :free y no sea
# intfloat/multilingual-e5-large, y guarda cada petición y su respuesta,
# sin la cabecera Authorization, en salidas/registro.jsonl, con el momento
# en que llegó. Antes de la primera petición y al final lee el uso de la
# clave en /api/v1/key, y sale con error si ha subido más de TOPE dólares
# (por defecto 1, el límite que tiene además la propia clave del
# libro). Los dos pasos de la integración continua van sin registro.py y
# sin clave, como el trabajo pruebas.
#
# Cada paso queda en salidas/NN-nombre.txt, numerado en el orden de
# ejecución (los intentos de RespuestaExactaTest tienen reservadas de la 04 a
# la 16, seis intentos con su recorte y la respuesta guardada, aunque falle
# antes: así el número de las salidas siguientes no depende de cuándo falla), con una cabecera (fecha, orden y lo que el paso necesita
# saber; en los que llaman a un modelo, las peticiones que vio registro.py
# por modelo pedido y, en las ejecuciones de la evaluación, por familia) y
# la salida real; las ejecuciones de ./mvnw verify, además, en
# NN-nombre-recortada.txt, con las líneas de Surefire, las de
# Testcontainers que arrancan contenedores, las de cada fallo y el
# resultado de Maven. Cada informe de la evaluación (target/evaluacion/ del
# proyecto) se copia a informes/NOMBRE.txt y su detalle a
# informes/NOMBRE-detalle.txt, y también va a salidas/NN-informe-nombre.txt
# con su cabecera; el de JuezTest (target/juez.txt), a
# salidas/NN-informe-juez.txt. Lo que guarda RegistroSalidasAdvisor (una
# carpeta salidas/AAAA-MM-DD/ dentro del proyecto, también en las pruebas)
# se copia al terminar a salidas/registro-salidas. Las rutas de OBRA se
# cambian por «…», la carpeta personal por «~» (también en las cabeceras)
# y el usuario de la máquina por «…». Lo que escribe en la terminal queda
# en salidas/terminal.txt.
set -euo pipefail
cd "$(dirname "$0")"
CARPETA=$(pwd)
REPO=$(cd ../.. && pwd)
OBRA=${OBRA:-$REPO/.prueba/cap16}
REF=${REF:-HEAD}
TOPE=${TOPE:-1}
CUPO=${CUPO:-300}
URL=https://openrouter.ai/api/v1
MODELO=nvidia/nemotron-3.5-super-vl:free
FECHADO=nvidia/nemotron-3.5-super-vl-20261015
JUEZ=particle-ai/particle-1:free
FECHADO_JUEZ=particle-ai/particle-1-20261027
EMBEDDINGS=intfloat/multilingual-e5-large
PGVECTOR=pgvector/pgvector@sha256:63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d
RYUK=testcontainers/ryuk@sha256:7c1a8a9a47c780ed0f983770a662f80deb115d95cce3e2daa3d12115b8cd28f0
M2=$HOME/.m2/repository/org/springframework/ai
JAR_CHAT=$M2/spring-ai-client-chat/2.1.1/spring-ai-client-chat-2.1.1.jar
JAR_COMMONS=$M2/spring-ai-commons/2.1.1/spring-ai-commons-2.1.1.jar
PASOS=$CARPETA/pasos
SALIDAS=$CARPETA/salidas
INFORMES=$CARPETA/informes
PROYECTO=$OBRA/cap16/catalogo
LIMPIA=$OBRA/ci/catalogo
PAQUETE=src/main/java/com/ejemplo/catalogo/asistente
PRUEBAS=src/test/java/com/ejemplo/catalogo/asistente
RECURSOS=src/main/resources
EVALUACION=target/evaluacion
recorta() {  # las rutas de la máquina, fuera de las salidas
  sed -e "s|$OBRA|…|g" -e "s|$CARPETA|…/cap16|g" -e "s|$HOME|~|g" \
    -e "s| by $USER in | by … in |g"
}

# comparar: OBRA/cap16/catalogo y OBRA/documentos/casos.json frente a los
# de ejemplos del commit REF.
comparar() {
  local tmp arbol iguales=si
  for ruta in ejemplos/cap16/catalogo ejemplos/documentos/casos.json; do
    if ! git -C "$REPO" cat-file -e "${REF}:$ruta" 2>/dev/null; then
      echo "$ruta no está en ${REF}: haz commit y lanza" >&2
      echo "./ejecutar.sh comparar para compararlo con lo que ha quedado en $OBRA." >&2
      return 2
    fi
  done
  [[ -d "$PROYECTO" && -f "$OBRA/documentos/casos.json" ]] ||
    { echo "No hay $PROYECTO: lanza antes ./ejecutar.sh." >&2; return 1; }
  tmp=$(mktemp -d)
  git -C "$REPO" archive "$REF" ejemplos/cap16/catalogo ejemplos/documentos/casos.json |
    tar -x -C "$tmp"
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    arbol=$(git -C "$REPO" rev-parse "${REF}:ejemplos/cap16/catalogo")
    echo
    echo "Orden: diff -r --exclude=target --exclude=salidas <ejemplos/cap16/catalogo de $REF> …/cap16/catalogo"
    echo "Árbol comparado: $arbol (git rev-parse ${REF}:ejemplos/cap16/catalogo)"
    if diff -r --exclude=target --exclude=salidas "$tmp/ejemplos/cap16/catalogo" \
        "$PROYECTO" > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      iguales=no
      recorta < "$tmp/diff" | sed "s|$tmp|<$REF>|g"
    fi
    echo
    echo "Orden: diff <(jq 'del(.hostiles)' <ejemplos/documentos/casos.json de $REF>) <(jq 'del(.hostiles)' …/documentos/casos.json)"
    echo "(sin la familia hostiles, que añade el capítulo 17)"
    echo "Objeto comparado: $(git -C "$REPO" rev-parse "${REF}:ejemplos/documentos/casos.json")"
    if diff <(jq 'del(.hostiles)' "$tmp/ejemplos/documentos/casos.json") \
        <(jq 'del(.hostiles)' "$OBRA/documentos/casos.json") > "$tmp/diff"; then
      echo "Sin diferencias."
    else
      iguales=no
      recorta < "$tmp/diff"
    fi
  } > "$SALIDAS/final-diff.txt"
  rm -rf "${tmp:?}"
  if [[ "$iguales" == si ]]; then
    echo "Comparación con ejemplos/cap16/catalogo y ejemplos/documentos/casos.json de ${REF}: sin diferencias."
  else
    echo "Comparación con ejemplos de ${REF}: hay diferencias (salidas/final-diff.txt)."
    return 1
  fi
}

if [[ "${1-}" == comparar ]]; then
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
for programa in git curl jq python3 java javap rsync docker; do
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
for ruta in ejemplos/cap15/catalogo/pom.xml ejemplos/cap15/pasos/catalogo/prompts/extraer-ficha-sin-garantia.st \
    ejemplos/documentos/correos/esperadas.json ejemplos/documentos/preguntas.json \
    ejemplos/documentos/peticiones.json ejemplos/partida-docker-kubernetes/catalogo/.github/workflows/catalogo.yaml; do
  if ! git -C "$REPO" cat-file -e "${REF}:$ruta" 2>/dev/null; then
    echo "No encuentro $ruta en $REF." >&2
    exit 1
  fi
done
for jar in "$JAR_CHAT" "$JAR_COMMONS"; do
  [[ -f "$jar" ]] || { echo "Falta $jar: lo descarga ./mvnw verify en este capítulo." >&2; exit 1; }
done
for imagen in "$PGVECTOR" "$RYUK"; do
  docker image inspect "$imagen" >/dev/null 2>&1 ||
    { echo "Falta la imagen $imagen: descárgala con docker pull." >&2; exit 1; }
done
habia_ryuk=$(docker image inspect testcontainers/ryuk:0.14.0 >/dev/null 2>&1 && echo sí || echo no)
DOCKER_HOST=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
export DOCKER_HOST
restantes=$(curl -s "$URL/key" -H "Authorization: Bearer $OPENROUTER_API_KEY" |
  jq -r '.data.free_model_daily_requests.remaining // empty')
if [[ -z "$restantes" ]]; then
  echo "No he podido leer en $URL/key las peticiones gratuitas que quedan hoy." >&2
  exit 1
fi
if [[ "$restantes" -lt "$CUPO" ]]; then
  echo "Quedan $restantes peticiones gratuitas hoy y el guion necesita unas $CUPO:" >&2
  echo "lánzalo mañana o con CUPO=<menos> si sabes que bastan." >&2
  exit 1
fi

tmp=$(mktemp -d)
registro=""
parar_procesos() {  # registro.py, si sigue vivo
  if [[ -n "$registro" ]]; then kill -TERM -- -"$registro" 2>/dev/null || true; fi
}
limpiar_docker() {  # Ryuk se borra solo unos segundos después de que acabe Maven
  local i
  for i in $(seq 30); do
    [[ -z "$(docker ps -aq --filter label=org.testcontainers=true)" ]] && break
    sleep 2
  done
}
trap 'parar_procesos; limpiar_docker; rm -rf "${tmp:?}"' EXIT
mkdir -p "$SALIDAS" "$INFORMES"
rm -f "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl "${INFORMES:?}"/*.txt
rm -rf "${SALIDAS:?}/registro-salidas"
rm -rf "${OBRA:?}"
mkdir -p "$OBRA/cap16"
n=0
ultimo_codigo=0

# La lista de modelos del día, para las cabeceras: no necesita clave.
curl -s "$URL/models" -o "$tmp/lista.json"
fechado() {
  jq -r --arg m "$1" '(.data[] | select(.id == $m) | .canonical_slug) // "no está"' \
    "$tmp/lista.json" | sed -n 1p
}
hoy=$(fechado "$MODELO")
hoy_juez=$(fechado "$JUEZ")
for m in "$hoy" "$hoy_juez"; do
  if [[ "$m" == "no está" ]]; then
    echo "$MODELO o $JUEZ ya no está en $URL/models." >&2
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

guardado() { printf '%-34s guardado\n' "$(basename "$fichero" .txt)"; }

lineas_registro() { wc -l < "$SALIDAS/registro.jsonl" | tr -d ' '; }

# gasto <desde> [<hasta>]: por modelo pedido, las peticiones POST que vio
# registro.py entre esas líneas, con sus códigos HTTP, los tokens de
# entrada y de salida y la suma de usage.cost.
gasto() {
  sed -n "$1,${2:-\$}p" "$SALIDAS/registro.jsonl" | python3 -c '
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
if not modelos:
    print("Ninguna petición POST.")
for modelo, (n, entrada, salida, coste, codigos) in modelos.items():
    http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(codigos.items()))
    peticiones = "petición" if n == 1 else "peticiones"
    dolares = f"{coste:.10f}".rstrip("0").rstrip(".")
    print(f"{modelo}: {n} {peticiones} ({http}); "
          f"tokens: {entrada} de entrada, {salida} de salida; usage.cost sumado: {dolares}")
'
}

# familias <desde> [<hasta>]: las mismas peticiones POST, por familia de la
# evaluación, por lo que lleva el cuerpo: las del juez, por el modelo; las
# de herramientas, por llevar tools; las de fichas, por el prompt de
# sistema de extraer-ficha.st; las de /embeddings, aparte; el resto, las
# de preguntas.
familias() {
  sed -n "$1,${2:-\$}p" "$SALIDAS/registro.jsonl" | python3 -c '
import json, sys
from collections import Counter
JUEZ = sys.argv[1]
orden = ["fichas", "preguntas", "herramientas", "juez", "embeddings"]
cuenta = {f: Counter() for f in orden}
for linea in sys.stdin:
    r = json.loads(linea)
    if r["metodo"] != "POST":
        continue
    p = r["peticion"] or {}
    textos = " ".join(str(m.get("content")) for m in p.get("messages") or [])
    if r["ruta"].endswith("/embeddings"):
        f = "embeddings"
    elif p.get("model") == JUEZ:
        f = "juez"
    elif p.get("tools"):
        f = "herramientas"
    elif "Extraes la ficha de producto" in textos:
        f = "fichas"
    else:
        f = "preguntas"
    cuenta[f][r["codigo"]] += 1
for f in orden:
    c = cuenta[f]
    if not c:
        continue
    total = sum(c.values())
    http = ", ".join(f"{v} con HTTP {k}" for k, v in sorted(c.items()))
    print(f"{f}: {total} ({http})")
' "$JUEZ"
}

# cabecera <orden> <resultado> <antes> [segundos]: la de cada paso que
# ejecuta; <resultado> es la línea del código de salida. Con
# PASO_MODELO=resumen, las peticiones que vio registro.py desde <antes>,
# por modelo pedido, y con PASO_FAMILIAS=si, también por familia.
cabecera() {
  echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
  echo "Orden: $1"
  echo "$2"
  if [[ -n "${4:-}" ]]; then echo "Duración (date +%s, antes y después): $4 s"; fi
  if [[ "${PASO_MODELO:-}" == resumen ]]; then
    echo "Peticiones que vio registro.py: $(($(lineas_registro) - $3 + 1)), por modelo pedido:"
    gasto "$3" | sed 's/^/  /'
    if [[ -n "${PASO_FAMILIAS:-}" ]]; then
      echo "Las peticiones POST, por familia (por lo que lleva cada cuerpo):"
      familias "$3" | sed 's/^/  /'
    fi
  elif [[ -n "${PASO_MODELO:-}" ]]; then echo "Modelo: $PASO_MODELO"; fi
}

# paso <carpeta> <nombre> <orden en texto> <orden…>: la ejecuta en
# <carpeta> y guarda su salida (también la de error) con la cabecera y el
# código, que deja en ultimo_codigo.
paso() {
  local carpeta=$1 nombre=$2 orden=$3 codigo antes inicio segundos
  shift 3
  siguiente "$nombre"
  antes=$(($(lineas_registro) + 1))
  inicio=$(date +%s)
  set +e
  (cd "$carpeta" && "$@") > "$tmp/salida" 2>&1
  codigo=$?
  set -e
  ultimo_codigo=$codigo
  segundos=$(($(date +%s) - inicio))
  {
    cabecera "$orden" "Código de salida: $codigo" "$antes" "${PASO_TIEMPO:+$segundos}"
    echo
    tr -d '\r' < "$tmp/salida"
  } | recorta > "$fichero"
  printf '%-34s salida %s\n' "$(basename "$fichero" .txt)" "$codigo"
  return 0
}

# consulta <nombre> <orden del texto> <orden…>: una orden que no pasa por
# Maven, en OBRA/cap16/catalogo, con su cabecera y su código de salida.
consulta() {
  local nombre=$1 orden=$2
  shift 2
  paso "$PROYECTO" "$nombre" "$orden" "$@"
}

# corte <fichero>: Surefire, Testcontainers, cada fallo (con cada causa
# distinta una vez) y el resultado de Maven; las líneas de más de 240
# caracteres, cortadas, salvo las de expected: y but was: de AssertJ.
corte() {
  grep -E '^\[(INFO|ERROR|WARNING)\] (Running |Tests run|BUILD|Tests? |Total time|Failures:|Errors:)|^\[ERROR\] +[A-Za-z0-9.]+Test[.#]|^\[ERROR\] com\.ejemplo\.|Ryuk started|Creating container for image|Container is started|Guardada en |^(org\.opentest4j|jakarta\.|tools\.jackson|org\.springframework)[A-Za-z.]*(Exception|Error)|^expected: |^ but was: |^Caused by: ' "$1" |
    sed -E 's/^[0-9T:.+-]+ +INFO [0-9]+ --- \[[^]]*\] \[ *main\] /    /' |
    awk '/^Caused by: / && visto[$0]++ { next }
      /^(expected| but was): / { print; next } { print substr($0, 1, 240) }' || true
}

recortar() {  # recortar <nombre>: el recorte del paso anterior
  local completo
  completo=$(anterior 0)
  siguiente "$1-recortada"
  { echo "Recorte de $(basename "$completo"): las líneas de Surefire, las de"
    echo "Testcontainers que arrancan contenedores (sin la fecha ni el proceso),"
    echo "las de cada fallo y el resultado de Maven, cortadas a 240 caracteres"
    echo "salvo las de expected: y but was:."
    echo; corte "$completo"; } > "$fichero"
  guardado
}

# verificar <carpeta> <nombre> <qué>: ./mvnw verify sin modelo ni clave,
# con su tiempo y su recorte.
verificar() {
  local carpeta=$1
  PASO_TIEMPO=si PASO_MODELO="sin modelo: ./mvnw verify sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL" \
    paso "$carpeta" "$2" "cd ${carpeta#"$OBRA/"} && ./mvnw verify (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $3)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify
  recortar "$2"
}

# con_modelo <nombre> <qué> <argumentos de ./mvnw verify…>: con los modelos
# por registro.py, su tiempo, las peticiones en la cabecera y su recorte.
# Apunta el tramo de registro.jsonl del paso en tramos, para el coste.
tramos=()
con_modelo() {
  local nombre=$1 que=$2 desde
  shift 2
  desde=$(($(lineas_registro) + 1))
  PASO_TIEMPO=si PASO_MODELO=resumen \
    paso "$PROYECTO" "$nombre" "./mvnw verify $* (OPENROUTER_API_KEY, MODELO_CHAT=$MODELO, MODELO_EMBEDDINGS=$EMBEDDINGS; PROVEEDOR_URL=$via, registro.py, que reenvía a $URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST; $que)" \
    env "PROVEEDOR_URL=$via" "MODELO_CHAT=$MODELO" "MODELO_EMBEDDINGS=$EMBEDDINGS" \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify "$@"
  tramos+=("$nombre:$desde:$(lineas_registro)")
  recortar "$nombre"
}

# evaluar <nombre> <informe> <qué> <argumentos de ./mvnw verify…>: una
# ejecución de la evaluación, con las peticiones por familia, y su informe
# copiado a informes/<informe>.txt y a salidas.
evaluar() {
  local nombre=$1 informe=$2 que=$3
  shift 3
  rm -rf "${PROYECTO:?}/$EVALUACION"
  PASO_FAMILIAS=si con_modelo "$nombre" "$que" "$@"
  siguiente "informe-$nombre"
  if [[ -f "$PROYECTO/$EVALUACION/evaluacion.txt" ]]; then
    recorta < "$PROYECTO/$EVALUACION/evaluacion.txt" > "$INFORMES/$informe.txt"
    recorta < "$PROYECTO/$EVALUACION/evaluacion-detalle.txt" > "$INFORMES/$informe-detalle.txt"
  fi
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: $EVALUACION/evaluacion.txt, el que escribe EvaluacionTest al acabar"
    echo "en $(basename "$(anterior 2)"), copiado a informes/$informe.txt (el detalle,"
    echo "$EVALUACION/evaluacion-detalle.txt, a informes/$informe-detalle.txt)"
    echo
    if [[ -f "$INFORMES/$informe.txt" ]]; then cat "$INFORMES/$informe.txt"
    else echo "No está: la evaluación no llegó al final."; fi; } > "$fichero"
  guardado
}

# comparacion <nombre> <orden en texto> <orden…>: un diff entre informes,
# en ejemplos/cap16.
comparacion() {
  local nombre=$1 orden=$2
  shift 2
  paso "$CARPETA" "$nombre" "$orden" "$@"
}

# huella <etiqueta> <fijada>: si la etiqueta apunta a la huella fijada.
huella() {
  local digests
  digests=$(docker image inspect "$1" --format '{{join .RepoDigests " "}}' 2>/dev/null || true)
  if [[ "$digests" == *"${2#*@}"* ]]; then echo "$1: la huella fijada (${2#*@})"
  else echo "Aviso: $1 apunta a otra huella: $digests"; fi
}

principal() {
  set -e
  trap 'parar_procesos; limpiar_docker' EXIT
  echo "Pasos del capítulo 16 en $OBRA, $(date '+%Y-%m-%d %H:%M')"
  echo "Modelo de chat del libro: $MODELO ($hoy)"
  [[ "$hoy" == "$FECHADO" ]] || echo "Aviso: $MODELO sirve hoy $hoy, no $FECHADO."
  echo "Juez: $JUEZ ($hoy_juez)"
  [[ "$hoy_juez" == "$FECHADO_JUEZ" ]] || echo "Aviso: $JUEZ sirve hoy $hoy_juez, no $FECHADO_JUEZ."
  echo "$(java -version 2>&1 | sed -n 1p); $(curl --version | sed -n 1p | cut -d' ' -f1-2); $(jq --version); $(python3 --version)"
  echo "Docker $(docker version --format '{{.Client.Version}} (motor {{.Server.Version}})')"
  echo "catalogo de partida: ejemplos/cap15/catalogo de $REF ($(git -C "$REPO" rev-parse --short "$REF"))"
  echo "Peticiones gratuitas que quedan hoy, según $URL/key: $restantes (el guion pide $CUPO)"
  echo "Etiqueta testcontainers/ryuk:0.14.0 antes del guion: $habia_ryuk"
  echo
  local uso_antes uso_despues registro_puerto i suma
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

  echo "El catalogo del capítulo 15"
  git -C "$REPO" archive "$REF" ejemplos/cap15/catalogo ejemplos/cap15/pasos/catalogo/prompts \
    ejemplos/documentos | tar -x -C "$tmp"
  cp -R "$tmp/ejemplos/cap15/catalogo" "$OBRA/cap16/"
  mkdir -p "$OBRA/documentos"
  (cd "$tmp/ejemplos/documentos" && cp -R correos manuales politicas preguntas.json \
    peticiones.json README.md "$OBRA/documentos/")
  cp "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st" "$tmp/extraer-ficha.st"
  siguiente copia
  {
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Orden: git archive $REF ejemplos/cap15/catalogo ejemplos/documentos,"
    echo "copiados a cap16/catalogo/ y documentos/ (sin hostiles/, que el 16 no usa)"
    echo "Commit: $(git -C "$REPO" rev-parse "$REF")"
    echo "Copiado (find cap16/catalogo documentos -type f | sort):"
    (cd "$OBRA" && find cap16/catalogo documentos -type f | sort)
  } > "$fichero"
  guardado
  consulta clave-antes "curl -s $URL/key -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'" \
    sh -c "curl -s '$URL/key' -H \"Authorization: Bearer \$OPENROUTER_API_KEY\" | jq '.data | {usage, limit, limit_remaining, is_free_tier, free_model_daily_requests}'"
  echo

  echo "Lo que se comprueba sin juez"
  cp "$PASOS/catalogo/DocumentosService.java" "$PROYECTO/$PAQUETE/"
  consulta documentos-diff "diff <DocumentosService.java del 15> $PAQUETE/DocumentosService.java" \
    diff "$tmp/ejemplos/cap15/catalogo/$PAQUETE/DocumentosService.java" "$PAQUETE/DocumentosService.java"
  cp "$PASOS/catalogo/Comprobaciones.java" "$PROYECTO/$PRUEBAS/"
  # Error provocado 1: el texto exacto de una respuesta, comparado con el
  # de la primera ejecución, hasta que falla (seis veces como mucho).
  cp "$PASOS/catalogo/RespuestaExactaTest.java" "$PROYECTO/$PRUEBAS/"
  for i in 1 2 3 4 5 6; do
    con_modelo "respuesta-exacta-$i" "ejecución $i de RespuestaExactaTest; la primera guarda la respuesta" \
      -Dgroups=modelo -Dtest=RespuestaExactaTest
    if [[ "$i" == 1 ]]; then
      consulta respuesta-esperada "cat src/test/resources/respuesta-esperada.txt" \
        cat src/test/resources/respuesta-esperada.txt
    elif [[ "$ultimo_codigo" != 0 ]]; then
      break
    fi
  done
  n=16  # de la 04 a la 16, reservadas a los intentos, aunque falle antes
  rm -f "$PROYECTO/$PRUEBAS/RespuestaExactaTest.java" "$PROYECTO/src/test/resources/respuesta-esperada.txt"
  rmdir "$PROYECTO/src/test/resources" 2>/dev/null || true
  echo

  echo "Un juego de casos"
  cp "$PASOS/documentos/casos.jq" "$OBRA/documentos/"
  consulta casos "cd ../../documentos && cat casos.jq && jq -n --slurpfile e correos/esperadas.json --slurpfile p preguntas.json --slurpfile h peticiones.json -f casos.jq > casos.json && jq '{fichas: (.fichas | length), preguntas: (.preguntas | length), herramientas: (.herramientas | length)}' casos.json" \
    sh -c "cd ../../documentos && cat casos.jq && echo && jq -n --slurpfile e correos/esperadas.json --slurpfile p preguntas.json --slurpfile h peticiones.json -f casos.jq > casos.json && jq '{fichas: (.fichas | length), preguntas: (.preguntas | length), herramientas: (.herramientas | length)}' casos.json"
  rm -f "$OBRA/documentos/casos.jq"
  consulta casos-primeros "jq '.fichas[0], .preguntas[0], .herramientas[0]' ../../documentos/casos.json" \
    jq '.fichas[0], .preguntas[0], .herramientas[0]' ../../documentos/casos.json
  cp "$PASOS/catalogo/pom.xml" "$PROYECTO/"
  consulta pom-diff "diff <pom.xml del 15> pom.xml" \
    diff "$tmp/ejemplos/cap15/catalogo/pom.xml" pom.xml
  cp "$PASOS/catalogo/Cap16Test.java" "$PASOS/catalogo/EvaluacionTest.java" \
    "$PASOS/catalogo/InformeEvaluacion.java" "$PASOS/catalogo/TextoDelJuez.java" "$PROYECTO/$PRUEBAS/"
  verificar "$PROYECTO" verify "con Cap16Test y EvaluacionTest, que el filtro deja fuera"
  evaluar evaluacion linea-base "la evaluación entera, la línea base" -Dgroups=evaluacion
  salida_linea_base=$(anterior 2)
  echo

  echo "El modelo como juez"
  consulta prompts-del-jar "javap -cp spring-ai-client-chat-2.1.1.jar -c -constants org.springframework.ai.chat.evaluation.RelevancyEvaluator | grep 'Your task'; javap -cp spring-ai-client-chat-2.1.1.jar -p -constants org.springframework.ai.chat.evaluation.FactCheckingEvaluator | grep PROMPT_TEXT (el jar de ~/.m2)" \
    sh -c "javap -cp '$JAR_CHAT' -c -constants org.springframework.ai.chat.evaluation.RelevancyEvaluator | grep 'Your task'; javap -cp '$JAR_CHAT' -p -constants org.springframework.ai.chat.evaluation.FactCheckingEvaluator | grep PROMPT_TEXT"
  consulta veredicto-del-jar "javap -cp spring-ai-client-chat-2.1.1.jar:spring-ai-commons-2.1.1.jar -c <cada evaluador> | sed -n '/EvaluationResponse evaluate/,/areturn/p' | grep -E 'content|strip|String yes|String\$|equalsIgnoreCase|EvaluationResponse.\"<init>\"' (el jar de ~/.m2)" \
    sh -c "for c in RelevancyEvaluator FactCheckingEvaluator; do echo \"== \$c\"; javap -cp '$JAR_CHAT:$JAR_COMMONS' -c org.springframework.ai.chat.evaluation.\$c | sed -n '/EvaluationResponse evaluate/,/areturn/p' | grep -E 'content|strip|String yes|String\$|equalsIgnoreCase|EvaluationResponse.\"<init>\"'; done"
  consulta firmas-del-jar "javap -cp spring-ai-client-chat-2.1.1.jar:spring-ai-commons-2.1.1.jar <las cinco clases> (el jar de ~/.m2)" \
    javap -cp "$JAR_CHAT:$JAR_COMMONS" org.springframework.ai.evaluation.Evaluator \
      org.springframework.ai.evaluation.EvaluationRequest org.springframework.ai.evaluation.EvaluationResponse \
      org.springframework.ai.chat.evaluation.RelevancyEvaluator org.springframework.ai.chat.evaluation.FactCheckingEvaluator
  cp "$PASOS/catalogo/JuezTest.java" "$PROYECTO/$PRUEBAS/"
  con_modelo juez "JuezTest, los límites del juez" -Dgroups=evaluacion -Dtest=JuezTest
  siguiente informe-juez
  { echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Fichero: target/juez.txt, el que escribe JuezTest al acabar en $(basename "$(anterior 2)")"
    echo
    if [[ -f "$PROYECTO/target/juez.txt" ]]; then recorta < "$PROYECTO/target/juez.txt"
    else echo "No está: JuezTest no llegó al final."; fi; } > "$fichero"
  guardado
  rm -f "$PROYECTO/$PRUEBAS/JuezTest.java"
  echo

  echo "Comparar ejecuciones"
  evaluar evaluacion-segunda segunda "la evaluación entera otra vez, sin cambiar nada" -Dgroups=evaluacion
  comparacion comparar-ruido "diff informes/linea-base.txt informes/segunda.txt" \
    diff informes/linea-base.txt informes/segunda.txt
  # El texto de cada respuesta de las preguntas, de los dos detalles.
  comparacion respuestas-ruido "diff <(respuestas informes/linea-base-detalle.txt) <(respuestas informes/segunda-detalle.txt), con respuestas() la línea respuesta: de cada pregunta-NN del detalle, con su caso delante" \
    bash -c '
      respuestas() { awk "/^[a-z]+-[0-9]+\$/ { caso = \$0 } caso ~ /^pregunta-/ && /^    respuesta: / { print caso \": \" substr(\$0, 16) }" "$1"; }
      diff <(respuestas informes/linea-base-detalle.txt) <(respuestas informes/segunda-detalle.txt)
      echo
      echo "Respuestas con otro texto: $(diff <(respuestas informes/linea-base-detalle.txt) <(respuestas informes/segunda-detalle.txt) | grep -c "^>") de $(respuestas informes/linea-base-detalle.txt | wc -l | tr -d " ")"'
  cp "$tmp/ejemplos/cap15/pasos/catalogo/prompts/extraer-ficha-sin-garantia.st" \
    "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st"
  consulta prompt-diff "diff <prompts/extraer-ficha.st del 15> $RECURSOS/prompts/extraer-ficha.st" \
    diff "$tmp/extraer-ficha.st" "$RECURSOS/prompts/extraer-ficha.st"
  verificar "$PROYECTO" verify-sin-garantia "con el cambio de una línea en prompts/extraer-ficha.st"
  evaluar evaluacion-sin-garantia sin-garantia "solo la familia de fichas, con el cambio de una línea" \
    -Dgroups=evaluacion -Dtest='EvaluacionTest#fichas'
  comparacion comparar-sin-garantia "diff <(grep '^ficha' informes/linea-base.txt) <(grep '^ficha' informes/sin-garantia.txt)" \
    bash -c "diff <(grep '^ficha' informes/linea-base.txt) <(grep '^ficha' informes/sin-garantia.txt)"
  cp "$tmp/extraer-ficha.st" "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st"
  echo

  echo "Qué corre y cuándo"
  consulta workflow-pruebas "git show ${REF}:ejemplos/partida-docker-kubernetes/catalogo/.github/workflows/catalogo.yaml | sed -n '/^jobs:/,/^  imagen:/p' (sin la última línea)" \
    sh -c "git -C '$REPO' show '${REF}:ejemplos/partida-docker-kubernetes/catalogo/.github/workflows/catalogo.yaml' | sed -n '/^jobs:/,/^  imagen:/p' | sed '\$d'"
  # El checkout del trabajo pruebas: el proyecto sin target/ ni salidas/.
  mkdir -p "$LIMPIA"
  rsync -a --exclude target --exclude salidas "$PROYECTO/" "$LIMPIA/"
  verificar "$LIMPIA" ci-pruebas "el paso run del trabajo pruebas, en una copia sin target/ ni salidas/"
  PASO_TIEMPO=si PASO_MODELO="ninguno: sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL, como en el trabajo pruebas" \
    paso "$LIMPIA" ci-evaluacion "cd ci/catalogo && ./mvnw verify -Dgroups=evaluacion -Dtest='EvaluacionTest#fichas' (sin OPENROUTER_API_KEY, MODELO_CHAT, MODELO_EMBEDDINGS ni PROVEEDOR_URL; TESTCONTAINERS_RYUK_DISABLED=false, TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock y DOCKER_HOST=$DOCKER_HOST)" \
    env -u OPENROUTER_API_KEY -u MODELO_CHAT -u MODELO_EMBEDDINGS -u PROVEEDOR_URL \
      TESTCONTAINERS_RYUK_DISABLED=false TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock \
      ./mvnw verify -Dgroups=evaluacion -Dtest='EvaluacionTest#fichas'
  recortar ci-evaluacion
  rm -rf "${OBRA:?}/ci"
  echo

  echo "Lo que decides"
  cp "$PASOS/catalogo/prompts/extraer-ficha-con-ejemplos.st" "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st"
  consulta prompt-ejemplos-diff "diff <prompts/extraer-ficha.st del 15> $RECURSOS/prompts/extraer-ficha.st" \
    diff "$tmp/extraer-ficha.st" "$RECURSOS/prompts/extraer-ficha.st"
  evaluar evaluacion-con-ejemplos con-ejemplos "solo la familia de fichas, con dos ejemplos en el prompt" \
    -Dgroups=evaluacion -Dtest='EvaluacionTest#fichas'
  comparacion comparar-con-ejemplos "diff <(grep '^ficha' informes/linea-base.txt) <(grep '^ficha' informes/con-ejemplos.txt)" \
    bash -c "diff <(grep '^ficha' informes/linea-base.txt) <(grep '^ficha' informes/con-ejemplos.txt)"
  cp "$tmp/extraer-ficha.st" "$PROYECTO/$RECURSOS/prompts/extraer-ficha.st"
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
  # /api/v1/key tarda en sumar las últimas peticiones: espera hasta 5 min a
  # que la diferencia llegue a la suma de usage.cost de registro.py.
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
    echo "dólares; las de cada paso que llama a los modelos, y la diferencia de"
    echo "usage en $URL/key."
    echo
    gasto 1
    local t nombre desde hasta
    for t in "${tramos[@]}"; do
      IFS=: read -r nombre desde hasta <<< "$t"
      echo
      echo "$nombre (líneas $desde a $hasta de registro.jsonl):"
      if [[ "$hasta" -lt "$desde" ]]; then echo "  ninguna petición"; continue; fi
      gasto "$desde" "$hasta" | sed 's/^/  /'
      case "$nombre" in evaluacion*) familias "$desde" "$hasta" | sed 's/^/  familia /' ;; esac
    done
    echo
    echo "usage de la clave: $uso_antes antes de la primera petición y $uso_despues al terminar"
    echo "Diferencia: $(python3 -c "print(f'{$uso_despues - $uso_antes:.10f}'.rstrip('0').rstrip('.'))") dólares"; } > "$fichero"
  guardado
  gasto 1 | sed 's/^/  /'
  grep '^Diferencia' "$fichero" | sed 's/^/  /'
  if python3 -c "import sys; sys.exit(0 if $uso_despues - $uso_antes > $TOPE else 1)"; then
    echo "El gasto pasa del tope de $TOPE dólares." >&2
    return 1
  fi
  echo "Pruebas de catalogo: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$(ls "$SALIDAS"/[0-9][0-9]-verify.txt | tail -1)" | tail -1 | sed -E 's/^\[[A-Z]+\] //')"
  echo "Evaluación, línea base: $(grep -h -E '^\[(INFO|ERROR|WARNING)\] Tests run:' "$salida_linea_base" | tail -1 | sed -E 's/^\[[A-Z]+\] //') ($(basename "$salida_linea_base"))"
  huella testcontainers/ryuk:0.14.0 "$RYUK"
  # 2: ejemplos/cap16 todavía sin commit; 1: diferencias.
  comparar
  [[ $? -ne 1 ]] || return 1
}

set +e
principal 2>&1 | tee "$tmp/terminal.txt"
estado=${PIPESTATUS[0]}
set -e
recorta < "$tmp/terminal.txt" > "$SALIDAS/terminal.txt"

if grep -rqF -- "$OPENROUTER_API_KEY" "$SALIDAS" "$INFORMES"; then
  rm -rf "${SALIDAS:?}"/*.txt "${SALIDAS:?}"/*.jsonl "${SALIDAS:?}/registro-salidas" "${INFORMES:?}"/*.txt
  echo "La clave apareció en una salida: borradas todas." >&2
  exit 1
fi
exit "$estado"
