-- La búsqueda de ProductosVectorizados, en SQL: :'pregunta' es el
-- vector de la pregunta, en el formato de texto de pgvector.
SELECT metadata->>'producto_id' AS producto_id,
       content,
       round((embedding <=> :'pregunta')::numeric, 4) AS distancia
FROM vector_store
ORDER BY embedding <=> :'pregunta'
LIMIT 5;

-- Con un umbral de similitud de 0,82: distancia menor que 1 - 0,82.
SELECT metadata->>'producto_id' AS producto_id,
       content,
       round((embedding <=> :'pregunta')::numeric, 4) AS distancia
FROM vector_store
WHERE embedding <=> :'pregunta' < 1 - 0.82
ORDER BY embedding <=> :'pregunta'
LIMIT 5;
