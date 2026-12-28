package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * Con el perfil vectores: sin argumentos, guarda en el almacén
 * vectorial un Document por producto. Con argumentos, el que es un
 * fichero se guarda entero como un Document más, y los demás son
 * preguntas: escribe lo que devuelve la búsqueda de cada una.
 */
@Component
@Profile("vectores")
public class ProductosVectorizados implements CommandLineRunner {

    static final Locale ES = Locale.of("es", "ES");

    private final VectorStore almacen;
    private final ProductoRepository productos;
    private final int topK;
    private final double umbral;

    public ProductosVectorizados(VectorStore almacen,
            ProductoRepository productos,
            @Value("${asistente.vectores.top-k:5}") int topK,
            @Value("${asistente.vectores.umbral:0.0}") double umbral) {
        this.almacen = almacen;
        this.productos = productos;
        this.topK = topK;
        this.umbral = umbral;
    }

    /** Un Document por producto: el nombre como texto. */
    public List<Document> guardar() {
        List<Document> documentos = productos.findAll().stream()
            .sorted(Comparator.comparing(Producto::id))
            .map(p -> Document.builder()
                .text(p.nombre())
                .metadata(Map.of(
                    "producto_id", p.id(),
                    "nombre", p.nombre(),
                    "precio", p.precio()))
                .build())
            .toList();
        almacen.add(documentos);
        return documentos;
    }

    /** El fichero entero, como un solo Document, sin metadatos. */
    public Document guardarFichero(Path fichero) throws IOException {
        Document documento = new Document(Files.readString(fichero));
        almacen.add(List.of(documento));
        return documento;
    }

    public List<Document> buscar(String pregunta) {
        return almacen.similaritySearch(SearchRequest.builder()
            .query(pregunta)
            .topK(topK)
            .similarityThreshold(umbral)
            .build());
    }

    @Override
    public void run(String... args) throws IOException {
        // Spring Boot pasa también las opciones, como la del perfil.
        List<String> argumentos = Arrays.stream(args)
            .filter(a -> !a.startsWith("--"))
            .toList();
        if (argumentos.isEmpty()) {
            List<Document> guardados = guardar();
            System.out.println("Guardados " + guardados.size()
                + " Document en el almacén vectorial:");
            for (Document d : guardados) {
                System.out.println("  " + d.getId() + "  producto_id "
                    + d.getMetadata().get("producto_id") + "  "
                    + d.getText());
            }
            return;
        }
        List<String> preguntas = new ArrayList<>();
        for (String argumento : argumentos) {
            Path ruta = Path.of(argumento);
            if (!Files.isRegularFile(ruta)) {
                preguntas.add(argumento);
                continue;
            }
            Document d = guardarFichero(ruta);
            System.out.printf(ES, "Guardado %s como un Document: %d"
                + " caracteres%n  id %s%n", ruta.getFileName(),
                d.getText().length(), d.getId());
        }
        for (String pregunta : preguntas) {
            List<Document> encontrados = buscar(pregunta);
            System.out.printf(ES, "«%s»%n  topK %d, umbral de similitud"
                + " %.2f: la búsqueda devuelve %d%n", pregunta, topK,
                umbral, encontrados.size());
            System.out.printf(FILA, "#", "texto", "producto_id", "precio",
                "distancia", "similitud");
            int puesto = 1;
            for (Document d : encontrados) {
                escribir(puesto++, d);
            }
        }
    }

    /** Una fila de la tabla: puesto, texto, producto_id, precio y las dos
     *  medidas. */
    static final String FILA = "%3s  %-26s %11s %9s %10s %10s%n";

    /** De un fichero guardado entero, el texto es su primera línea. */
    static void escribir(int puesto, Document d) {
        Map<String, Object> m = d.getMetadata();
        double distancia = ((Number) m.get("distance")).doubleValue();
        boolean producto = m.containsKey("producto_id");
        System.out.printf(FILA, puesto,
            producto ? d.getText()
                : "«" + d.getText().lines().findFirst().orElse("") + "»",
            producto ? m.get("producto_id") : "",
            producto ? String.format(ES, "%.2f €",
                ((Number) m.get("precio")).doubleValue()) : "",
            String.format(ES, "%.4f", distancia),
            String.format(ES, "%.4f", d.getScore()));
    }
}
