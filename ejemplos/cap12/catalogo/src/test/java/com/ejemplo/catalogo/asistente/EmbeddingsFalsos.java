package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.Embedding;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.embedding.EmbeddingRequest;
import org.springframework.ai.embedding.EmbeddingResponse;

/**
 * Un EmbeddingModel sin red: devuelve el vector que se le dio para cada
 * texto y apunta los textos que le piden.
 */
class EmbeddingsFalsos implements EmbeddingModel {

    static final int DIMENSION = 1024;

    private final Map<String, float[]> vectores;
    private final List<String> textos = new ArrayList<>();

    EmbeddingsFalsos(Map<String, float[]> vectores) {
        this.vectores = vectores;
    }

    /** Un vector de 1.024 números: los primeros, los dados; el resto, 0. */
    static float[] vector(float... primeros) {
        float[] v = new float[DIMENSION];
        System.arraycopy(primeros, 0, v, 0, primeros.length);
        return v;
    }

    @Override
    public EmbeddingResponse call(EmbeddingRequest request) {
        List<Embedding> resultados = new ArrayList<>();
        for (String texto : request.getInstructions()) {
            textos.add(texto);
            float[] v = vectores.get(texto);
            if (v == null) {
                throw new IllegalArgumentException(
                    "EmbeddingsFalsos no tiene vector para «" + texto + "»");
            }
            resultados.add(new Embedding(v, resultados.size()));
        }
        return new EmbeddingResponse(resultados);
    }

    @Override
    public float[] embed(Document document) {
        return embed(document.getText());
    }

    List<String> textos() {
        return List.copyOf(textos);
    }
}
