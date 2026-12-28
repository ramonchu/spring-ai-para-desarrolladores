# Spring AI para desarrolladores: código de los ejemplos

Código de acompañamiento del libro *Spring AI para desarrolladores.
Modelos de lenguaje en Spring Boot: salida estructurada, RAG con
PostgreSQL, herramientas, agentes y MCP* (edición 2027), de Ramón
Arnau. Es la carpeta `ejemplos/` que cita el libro, tal como quedó al
cerrarlo: el proyecto al acabar cada capítulo, las salidas medidas y
los documentos con los que trabaja.

El código se entiende con el libro al lado: aquí está lo que se
ejecutó, y en el texto, por qué y en qué orden.

## Qué hay

El proyecto de todo el libro es `catalogo`, la API REST en Spring Boot
de una tienda, a la que se le va poniendo encima un asistente. Cada
capítulo tiene su carpeta:

| Carpeta | Capítulo |
|---|---|
| `ejemplos/introduccion` | Introducción |
| `ejemplos/cap01` | 1. Qué es un modelo de lenguaje para un programador |
| `ejemplos/cap02` | 2. La primera llamada desde Spring Boot |
| `ejemplos/cap03` | 3. El cliente de chat |
| `ejemplos/cap04` | 4. Salida estructurada |
| `ejemplos/cap05` | 5. Cuando el proveedor falla |
| `ejemplos/cap06` | 6. *Embeddings* y distancia |
| `ejemplos/cap07` | 7. PostgreSQL con pgvector |
| `ejemplos/cap08` | 8. Trocear e ingerir |
| `ejemplos/cap09` | 9. Respuestas con su fuente |
| `ejemplos/cap10` | 10. Medir y mejorar la recuperación |
| `ejemplos/cap11` | 11. Memoria de conversación |
| `ejemplos/cap12` | 12. Herramientas que consultan |
| `ejemplos/cap13` | 13. Herramientas que cambian cosas |
| `ejemplos/cap14` | 14. Patrones de agente |
| `ejemplos/cap15` | 15. Servidor y cliente MCP |
| `ejemplos/cap16` | 16. Evaluar con un juego de casos |
| `ejemplos/cap17` | 17. Seguridad: órdenes escondidas y datos que no salen |
| `ejemplos/cap18` | 18. Observar: coste, latencia y respuesta por partes |
| `ejemplos/cap19` | 19. Desplegar el asistente |
| `ejemplos/apendice-a` | A. Migrar a las versiones del libro |
| `ejemplos/apendice-b` | B. Chuleta |

Y además:

- `ejemplos/catalogo`: el estado final, el mismo código de
  `ejemplos/cap19/catalogo` con la ruta de los documentos ajustada a
  su carpeta (`../documentos`).
- `ejemplos/documentos`: los manuales, las políticas y los correos de
  la tienda, los documentos con órdenes escondidas del capítulo 17 y
  los juegos de preguntas, peticiones y casos con los que se mide.
- `ejemplos/partida-docker-kubernetes/catalogo`: el proyecto de *Docker
  y Kubernetes para desarrolladores*, con su *workflow* y su *chart*,
  que miran los capítulos 16 y 19. El *workflow* es para leerlo: GitHub
  solo lanza los de `.github/workflows/` en la raíz de un repositorio.

En la carpeta de cada capítulo:

- `catalogo/`, el proyecto al acabar el capítulo (desde el 2). El 2
  trae también `partida/catalogo`, la copia de la que parte, todavía en
  Spring Boot 4.1.1, y el 15, `asistente-mcp/`, el cliente MCP;
- `pasos/`, los ficheros que el capítulo cambia, también en sus
  versiones intermedias;
- `salidas/`, lo que dio cada orden, incluidos los errores provocados,
  con la fecha y, si hubo modelo, su identificador fechado; y, en
  `registro.jsonl`, las peticiones al proveedor y sus respuestas, sin
  la cabecera `Authorization` y con los vectores recortados. Después de
  medir se retocaron comentarios en los capítulos 13 a 19 y, del 14 al
  19, se añadió el camino `ya_resuelta` de la bandeja de proveedores,
  que cuenta el 14: por eso la huella de su `final-diff.txt` no es la
  del `catalogo` de aquí;
- `informes/`, en los capítulos 16 a 18, los de la evaluación y las
  medidas;
- `ejecutar.sh`, el guion con el que se comprobó el capítulo (ver
  abajo), y `registro.py`, el intermediario que guarda las peticiones.
  El capítulo 1 tiene en su lugar `peticiones.sh` y los cuerpos JSON de
  `peticiones/`.

La tienda, los proveedores, los nombres y las direcciones de correo son
inventados para el libro.

## Cómo se usa con el libro

```bash
git clone https://github.com/ramonchu/spring-ai-para-desarrolladores.git
cd spring-ai-para-desarrolladores
mkdir -p ejemplos/mio
cp -R ejemplos/cap02/partida/catalogo ejemplos/mio/catalogo
```

Trabaja en `ejemplos/mio/catalogo`, que git ignora: desde ahí, las
órdenes del texto y la aplicación encuentran los documentos en
`../../documentos`. Escribe tú el código y, cuando quieras comparar,
mira `pasos/`, `salidas/` o el `catalogo` del capítulo. Para empezar en
un capítulo más adelante, copia en `ejemplos/mio/catalogo` el
`catalogo` del capítulo anterior.

Las pruebas de cualquier estado se pasan sin clave y sin gastar:

```bash
cd ejemplos/cap19/catalogo
./mvnw verify
```

Las que llaman a un modelo llevan las etiquetas `modelo` o `evaluacion`
y quedan fuera de esa orden. Desde el capítulo 7 las pruebas arrancan
PostgreSQL con Testcontainers, así que Docker tiene que estar en marcha;
con colima hacen falta además estas dos variables (capítulo 7):

```bash
export DOCKER_HOST="unix://${HOME}/.colima/default/docker.sock"
export TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock
```

## Requisitos y coste

Los del libro, introducción, «Qué necesitas»:

- Una terminal de macOS o de Linux; en Windows, la de WSL. En WSL no se
  ha probado.
- Una cuenta de OpenRouter, con su clave en `OPENROUTER_API_KEY`, y
  `curl` y `jq` (capítulo 1).
- Java 25 (capítulo 2). Maven lo descarga el `mvnw` de cada proyecto.
- Créditos en OpenRouter (desde el capítulo 6).
- Docker con Compose (desde el capítulo 7).
- kind, `kubectl` y Helm, solo para una sección opcional del 19.

Seguir el libro llama a modelos de OpenRouter con tu clave. El de chat
es gratuito, con un límite diario de peticiones que depende de los
créditos comprados. El de *embeddings* es de pago: en la fecha del
libro costaba 0,01 $ por millón de *tokens*, y los pasos de todos los
capítulos, una vez, 0,15 céntimos de dólar. Los precios, los límites y
los modelos gratuitos cambian; compruébalos en OpenRouter.

El origen del modelo de chat guarda las peticiones y puede entrenar con
ellas: mándale solo datos inventados, como los de `ejemplos/documentos`.
La clave no se escribe en ningún fichero de este repositorio.

## Los guiones `ejecutar.sh`

Son la comprobación del autor, y no hacen falta para seguir el texto:
rehacen cada capítulo en orden y vuelven a escribir sus `salidas/`. Los
de los capítulos se escribieron para un Mac con Apple Silicon y Docker
con colima, y del 2 al 19 se paran si Java no es la 25.0.5.1. Salvo los
de los apéndices, llaman a OpenRouter con tu clave y gastan peticiones;
los que usan el modelo de *embeddings* (del 6 al 11, el 14, del 16 al
19 y la introducción) gastan también créditos. La cabecera de cada
guion dice qué necesita.

| Guion | ¿Se puede lanzar desde aquí? |
|---|---|
| `cap01/peticiones.sh` | Sí, con `curl`, `jq` y la clave |
| `cap02/ejecutar.sh` | No: saca el proyecto de partida del repositorio de *Docker y Kubernetes*, que hay que indicarle en `DK`. Esos ficheros están en `cap02/partida/catalogo` |
| `cap03` a `cap19`, `introduccion` | Encuentran aquí todo lo que leen |
| `apendice-a/ejecutar.sh` | Sí, sin clave |
| `apendice-b/ejecutar.sh` | No: compara el código con el texto del apéndice, que no está aquí; además, usa `setsid`, que macOS no trae |

Los de `cap03` en adelante piden un clon con git, no una descarga en
ZIP, porque sacan el estado del capítulo anterior con
`git archive HEAD`. Los que usan Docker quieren las imágenes ya
descargadas por su huella (`docker pull`); los de los capítulos 16 a 19,
además, las bibliotecas que deja en `~/.m2` un `./mvnw verify`.

Desde un clon de este repositorio, en el Mac, se ha pasado entero el del
apéndice A. Los demás se pasaron en el repositorio de trabajo del libro, y aquí
solo se ha comprobado que está lo que leen.

Lanzar un guion borra y rehace las salidas medidas del libro; con
`git checkout -- ejemplos` vuelven las originales.

## Versiones con las que se ejecutó

| Pieza | Versión |
|---|---|
| Java | Temurin 25.0.5.1+2 |
| Spring Boot | 4.2.1 (la partida del capítulo 2, 4.1.1) |
| Spring AI | 2.1.1 |
| Maven | 3.10.3, con el `mvnw` de cada proyecto (la partida del capítulo 2, 3.9.16) |
| PostgreSQL y pgvector | 18 y 1.0.0 (imagen `pgvector/pgvector:1.0.0-pg18`) |
| Testcontainers | 2.0.5 |
| SDK de MCP para Java | 2.2.1 |
| Docker | cliente 29.10.2, motor 29.2.1 |
| Docker Compose | 5.8.1 |
| kind y Helm | 0.33.0 y 4.3.3 |
| `jq` | 1.8.2 |
| Python (solo los guiones y dos comparaciones) | 3.14.5 |

| Modelo, como se pide | Identificador fechado |
|---|---|
| `nvidia/nemotron-3.5-super-vl:free` (chat) | `nvidia/nemotron-3.5-super-vl-20261015` |
| `particle-ai/particle-1:free` (segundo modelo y juez) | `particle-ai/particle-1-20261027` |
| `intfloat/multilingual-e5-large` (*embeddings*) | `intfloat/multilingual-e5-large-20251117` |

Aun con temperatura 0 y semilla fija, la redacción de las respuestas
será otra en tu máquina. Cada capítulo dice qué se espera que se
mantenga.

## Licencia

El código y los documentos de este repositorio se publican con la
licencia MIT (ver `LICENSE`): puedes usarlos, copiarlos y cambiarlos
libremente. Los ficheros de terceros conservan la suya, indicada en su
cabecera, como el envoltorio de Maven de cada proyecto (`mvnw` y
`mvnw.cmd`, Apache 2.0, con el texto en `LICENSE-APACHE-2.0.txt`).
`ejemplos/cap01/salidas/modelos.json` es la respuesta del catálogo
público de OpenRouter, con las descripciones de cada proveedor, y queda
fuera de la licencia MIT. El texto del libro no forma parte de este repositorio.
