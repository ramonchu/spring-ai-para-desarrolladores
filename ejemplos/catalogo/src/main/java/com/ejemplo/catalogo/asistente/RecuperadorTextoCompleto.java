package com.ejemplo.catalogo.asistente;

import java.util.List;
import java.util.Map;
import java.util.regex.MatchResult;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

import org.springframework.ai.document.Document;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.retrieval.search.DocumentRetriever;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.vectorstore.filter.Filter;
import org.springframework.ai.vectorstore.filter.FilterExpressionTextParser;
import org.springframework.ai.vectorstore.pgvector.PgVectorFilterExpressionConverter;
import org.springframework.jdbc.core.simple.JdbcClient;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * Recupera los fragmentos por sus palabras, con el texto completo de
 * PostgreSQL: los que tienen alguna palabra de la pregunta, reducida a
 * la raíz con la configuración 'spanish', ordenados por ts_rank. Aplica
 * la expresión de filtro de la petición, como Filter.Expression o en
 * texto, igual que VectorStoreDocumentRetriever.
 */
public class RecuperadorTextoCompleto implements DocumentRetriever {

    // Una palabra: letras y cifras, con guiones dentro («KM-87»).
    private static final Pattern PALABRA =
        Pattern.compile("[\\p{L}\\p{N}]+(?:-[\\p{L}\\p{N}]+)*");
    private static final String CONSULTA = """
        SELECT id, content, metadata, ts_rank(texto, consulta) AS rango
        FROM vector_store,
             websearch_to_tsquery('spanish', :palabras) AS consulta
        WHERE texto @@ consulta %s
        ORDER BY rango DESC, id
        LIMIT :topK""";
    private static final TypeReference<Map<String, Object>> METADATOS =
        new TypeReference<>() { };

    private final JdbcClient jdbc;
    private final int topK;
    private final PgVectorFilterExpressionConverter filtros =
        new PgVectorFilterExpressionConverter();

    public RecuperadorTextoCompleto(JdbcClient jdbc, int topK) {
        this.jdbc = jdbc;
        this.topK = topK;
    }

    @Override
    public List<Document> retrieve(Query query) {
        return jdbc.sql(CONSULTA.formatted(filtro(query)))
            .param("palabras", cualquiera(query.text()))
            .param("topK", topK)
            .query((fila, n) -> Document.builder()
                .id(fila.getString("id"))
                .text(fila.getString("content"))
                .metadata(JsonMapper.shared().readValue(
                    fila.getString("metadata"), METADATOS))
                .score(fila.getDouble("rango"))
                .build())
            .list();
    }

    /**
     * Las palabras de la pregunta unidas con «or»: sin él,
     * websearch_to_tsquery pide todas en el mismo fragmento.
     */
    static String cualquiera(String pregunta) {
        return PALABRA.matcher(pregunta).results()
            .map(MatchResult::group)
            .collect(Collectors.joining(" or "));
    }

    /** La condición de la expresión de filtro, la misma de PgVectorStore. */
    private String filtro(Query query) {
        Object expresion = query.context()
            .get(VectorStoreDocumentRetriever.FILTER_EXPRESSION);
        if (expresion instanceof Filter.Expression e) {
            return "AND " + filtros.convertExpression(e);
        }
        if (expresion != null && !expresion.toString().isBlank()) {
            return "AND " + filtros.convertExpression(
                new FilterExpressionTextParser().parse(expresion.toString()));
        }
        return "";
    }
}
