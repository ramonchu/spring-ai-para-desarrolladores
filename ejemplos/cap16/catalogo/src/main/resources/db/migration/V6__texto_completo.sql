-- El texto de cada fragmento como tsvector: sus palabras reducidas a la
-- raíz con la configuración 'spanish', sin las vacías («el», «de»…). Es
-- una columna generada: PostgreSQL la calcula al guardar cada fila, y
-- PgVectorStore, que no la conoce, no tiene que escribirla.
ALTER TABLE vector_store
    ADD COLUMN texto tsvector
    GENERATED ALWAYS AS (to_tsvector('spanish', content)) STORED;

-- El índice GIN guarda, para cada raíz, las filas en las que sale.
CREATE INDEX vector_store_texto ON vector_store USING gin (texto);
