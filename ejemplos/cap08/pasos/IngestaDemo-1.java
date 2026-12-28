package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.util.List;
import java.util.Locale;
import java.util.TreeMap;

import org.springframework.ai.document.Document;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/**
 * Con el perfil ingesta: escribe los Document que devuelve TextReader,
 * uno por documento, y los metadatos del primero.
 */
@Component
@Profile("ingesta")
public class IngestaDemo implements CommandLineRunner {

    static final Locale ES = Locale.of("es", "ES");

    private final Ingesta ingesta;

    public IngestaDemo(Ingesta ingesta) {
        this.ingesta = ingesta;
    }

    @Override
    public void run(String... args) throws IOException {
        List<Document> documentos = ingesta.leer();
        System.out.printf(ES, "TextReader: %d Document%n", documentos.size());
        for (Document d : documentos) {
            Object producto = d.getMetadata().get("producto_id");
            System.out.printf(ES, "  %-30s %5d caracteres%s%n",
                d.getMetadata().get("fuente"), d.getText().length(),
                producto == null ? "" : "  producto_id " + producto);
        }
        Document primero = documentos.getFirst();
        System.out.println("Metadatos de " + primero.getMetadata().get("fuente")
            + ":");
        new TreeMap<>(primero.getMetadata()).forEach((clave, valor) ->
            System.out.printf("  %-12s %s%n", clave, valor));
    }
}
