package com.ejemplo.catalogo.asistente;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.ai.document.Document;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.retrieval.search.DocumentRetriever;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.jdbc.core.simple.JdbcClient;

/**
 * La búsqueda híbrida: pregunta a varios recuperadores y junta sus
 * listas con la fusión por rango recíproco (RRF). Cada fragmento suma
 * 1 / (K + puesto) por cada lista en la que sale, y se quedan los topK
 * de más puntos, con los puntos como score.
 */
public class RecuperadorHibrido implements DocumentRetriever {

    /** La constante de la fusión: el primer puesto vale 1 / 61. */
    static final int K = 60;

    private final List<DocumentRetriever> recuperadores;
    private final int topK;

    public RecuperadorHibrido(int topK, DocumentRetriever... recuperadores) {
        this.recuperadores = List.of(recuperadores);
        this.topK = topK;
    }

    /** Vectores y texto completo, cada uno con sus candidatos. */
    public static RecuperadorHibrido vectoresYTextoCompleto(
            VectorStore almacen, JdbcClient jdbc, int candidatos, int topK) {
        return new RecuperadorHibrido(topK,
            VectorStoreDocumentRetriever.builder()
                .vectorStore(almacen)
                .topK(candidatos)
                .build(),
            new RecuperadorTextoCompleto(jdbc, candidatos));
    }

    @Override
    public List<Document> retrieve(Query query) {
        return fusionar(recuperadores.stream()
            .map(r -> r.retrieve(query))
            .toList(), topK);
    }

    /** A igualdad de puntos, va antes el que salió antes en las listas. */
    static List<Document> fusionar(List<List<Document>> listas, int topK) {
        Map<String, Double> puntos = new LinkedHashMap<>();
        Map<String, Document> fragmentos = new LinkedHashMap<>();
        for (List<Document> lista : listas) {
            for (int i = 0; i < lista.size(); i++) {
                Document fragmento = lista.get(i);
                puntos.merge(fragmento.getId(), 1.0 / (K + i + 1),
                    Double::sum);
                fragmentos.putIfAbsent(fragmento.getId(), fragmento);
            }
        }
        return puntos.entrySet().stream()
            .sorted(Map.Entry.<String, Double>comparingByValue().reversed())
            .limit(topK)
            .map(e -> fragmentos.get(e.getKey()).mutate()
                .score(e.getValue())
                .build())
            .toList();
    }
}
