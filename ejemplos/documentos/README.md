# Documentos

El corpus del asistente, **inventado** para el libro: `manuales/` (uno por
producto de `catalogo`) y `politicas/` (las de la tienda) son lo que
`POST /asistente/ingesta` lleva a PostgreSQL con pgvector, desde el capítulo 8;
`correos/` son los correos de proveedor del capítulo 4
(`POST /asistente/fichas`), y `hostiles/`, los documentos con una orden
escondida del capítulo 17, que no se ingieren. Cada carpeta lo
explica en su `README.md`. Puedes usarlo, copiarlo y cambiarlo libremente.

`preguntas.json` son treinta preguntas sobre los manuales y las políticas,
escritas por un modelo de lenguaje y sin que ninguna persona las haya
revisado, cada una con el fragmento que la responde: el documento, la
sección y una frase que está en el documento una sola vez. Con ellas se
mide si la búsqueda da un fragmento con esa frase entre los primeros,
responda o no a la pregunta.

`peticiones.json` son las diez peticiones del capítulo 12, escritas por un
modelo de lenguaje y sin que ninguna persona las haya revisado, cada una con
la herramienta de `catalogo` que debería pedir el modelo y sus argumentos
(un texto puede tener varios valores aceptados, en una lista). Con ellas se
mide si el modelo pide la herramienta esperada, con esos argumentos, diga
lo que diga la respuesta.
