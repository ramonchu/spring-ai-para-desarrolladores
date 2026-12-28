package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.stream.Stream;

import org.springframework.ai.document.Document;
import org.springframework.ai.reader.TextReader;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.FileSystemResource;
import org.springframework.stereotype.Service;

/**
 * Lee los manuales y las políticas: un Document por fichero, con el
 * fichero en fuente y, en los manuales, el producto en producto_id.
 */
@Service
public class Ingesta {

    static final List<String> CARPETAS = List.of("manuales", "politicas");

    private final Path carpeta;

    public Ingesta(@Value("${asistente.documentos.carpeta}") String carpeta) {
        this.carpeta = Path.of(carpeta);
    }

    public List<Document> leer() throws IOException {
        List<Document> documentos = new ArrayList<>();
        for (String subcarpeta : CARPETAS) {
            for (Path fichero : ficheros(carpeta.resolve(subcarpeta))) {
                var lector = new TextReader(new FileSystemResource(fichero));
                String nombre = fichero.getFileName().toString();
                var metadatos = lector.getCustomMetadata();
                metadatos.put("fuente", subcarpeta + "/" + nombre);
                if (subcarpeta.equals("manuales")) {
                    // «1-teclado.md» es el manual del producto 1.
                    metadatos.put("producto_id", Integer.parseInt(
                        nombre.substring(0, nombre.indexOf('-'))));
                }
                documentos.addAll(lector.get());
            }
        }
        return documentos;
    }

    /** Los .md de la carpeta, por nombre, sin el README.md. */
    static List<Path> ficheros(Path carpeta) throws IOException {
        try (Stream<Path> todos = Files.list(carpeta)) {
            return todos
                .filter(f -> f.toString().endsWith(".md"))
                .filter(f -> !f.getFileName().toString().equals("README.md"))
                .sorted()
                .toList();
        }
    }
}
