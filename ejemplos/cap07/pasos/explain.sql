EXPLAIN SELECT id FROM vector_store
ORDER BY embedding <=> :'pregunta' LIMIT 5;

ANALYZE vector_store;

EXPLAIN SELECT id FROM vector_store
ORDER BY embedding <=> :'pregunta' LIMIT 5;

SET enable_seqscan = off;

EXPLAIN SELECT id FROM vector_store
ORDER BY embedding <=> :'pregunta' LIMIT 5;
