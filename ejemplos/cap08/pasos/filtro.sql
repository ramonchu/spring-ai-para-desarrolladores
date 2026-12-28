-- La condición que escribe PgVectorStore para una expresión de filtro,
-- con un campo de los metadatos que existe y con uno que no.
SELECT count(*) AS con_fuente FROM vector_store
WHERE metadata::jsonb @@ '$."fuente" == "politicas/garantia.md"'::jsonpath;
SELECT count(*) AS con_documento FROM vector_store
WHERE metadata::jsonb @@ '$."documento" == "politicas/garantia.md"'::jsonpath;
