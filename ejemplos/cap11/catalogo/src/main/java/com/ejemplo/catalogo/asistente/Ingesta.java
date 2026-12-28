package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Stream;

import org.springframework.ai.document.Document;
import org.springframework.ai.reader.TextReader;
import org.springframework.ai.transformer.splitter.TokenTextSplitter;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.FilterExpressionBuilder;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.FileSystemResource;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * La cadena de ingesta: lee los manuales y las políticas, los trocea por
 * secciones, parte las que no caben en tamano-fragmento y guarda los
 * fragmentos en el almacén vectorial. Repetirla deja las mismas filas.
 */
@Service
public class Ingesta {

    static final List<String> CARPETAS = List.of("manuales", "politicas");

    public record Resultado(int documentos, int fragmentos) {
    }

    private final VectorStore almacen;
    private final Path carpeta;
    private final TroceadorMarkdown troceador = new TroceadorMarkdown();
    private final TokenTextSplitter divisor;

    public Ingesta(VectorStore almacen,
            @Value("${asistente.documentos.carpeta}") String carpeta,
            @Value("${asistente.ingesta.tamano-fragmento}") int tamano,
            @Value("${asistente.ingesta.solape}") int solape) {
        this.almacen = almacen;
        this.carpeta = Path.of(carpeta);
        this.divisor = TokenTextSplitter.builder()
            .withChunkSize(tamano)
            .withChunkOverlap(solape)
            .build();
    }

    /**
     * Borra los fragmentos de cada documento y guarda los nuevos, en una
     * transacción: si falla el modelo de embeddings, no se borra nada.
     */
    @Transactional
    public Resultado ingerir() throws IOException {
        List<Document> documentos = leer();
        List<Document> fragmentos = trocear(documentos).stream()
            .map(Ingesta::conIdentificador)
            .toList();
        var filtro = new FilterExpressionBuilder();
        for (Document documento : documentos) {
            Object fuente = documento.getMetadata().get("fuente");
            almacen.delete(filtro.eq("fuente", fuente).build());
        }
        almacen.add(fragmentos);
        return new Resultado(documentos.size(), fragmentos.size());
    }

    /**
     * El mismo fragmento, con un identificador que sale de su fuente, su
     * sección y su número de parte: el mismo en cada ingesta.
     */
    static Document conIdentificador(Document fragmento) {
        Map<String, Object> metadatos = new HashMap<>(fragmento.getMetadata());
        // El id del Document de la sección, aleatorio en cada ingesta.
        metadatos.remove("parent_document_id");
        String clave = metadatos.get("fuente") + "\n" + metadatos.get("seccion")
            + "\n" + metadatos.get("chunk_index");
        byte[] bytes = clave.getBytes(StandardCharsets.UTF_8);
        String id = UUID.nameUUIDFromBytes(bytes).toString();
        return new Document(id, fragmento.getText(), metadatos);
    }

    public List<Document> trocear(List<Document> documentos) {
        return divisor.apply(troceador.apply(documentos));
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
