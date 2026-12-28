package com.ejemplo.catalogo.asistente;

import java.util.Arrays;
import java.util.List;

import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.embedding.EmbeddingResponse;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

@Component
@Profile("similitud")
public class SimilitudDemo implements CommandLineRunner {

    private final EmbeddingModel modelo;

    public SimilitudDemo(EmbeddingModel modelo) {
        this.modelo = modelo;
    }

    @Override
    public void run(String... args) {
        float[] vector = modelo.embed("Teclado mecánico");
        System.out.println("Dimensión: " + vector.length);
        System.out.println("Primeros valores: "
            + Arrays.toString(Arrays.copyOf(vector, 4)));

        EmbeddingResponse respuesta =
            modelo.embedForResponse(List.of("Teclado mecánico"));
        System.out.println("Modelo: " + respuesta.getMetadata().getModel());
        System.out.println("Tokens: "
            + respuesta.getMetadata().getUsage().getPromptTokens());
    }
}
