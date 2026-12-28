package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.util.Arrays;
import java.util.IntSummaryStatistics;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;

import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.embedding.EmbeddingOptions;
import org.springframework.ai.embedding.EmbeddingRequest;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.retrieval.search.DocumentRetriever;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.tokenizer.JTokkitTokenCountEstimator;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.Filter;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * Con el perfil ingesta. Sin argumentos, escribe los Document que
 * devuelve TextReader; «trocear» escribe los fragmentos y su tamaño en
 * tokens de jtokkit (con una fuente detrás, también su texto); «medir»,
 * además, los del modelo de embeddings, con una petición por fragmento;
 * «ingerir» lanza la ingesta, y «buscar» escribe lo que devuelve la
 * búsqueda de cada pregunta, con asistente.vectores.filtro si lo hay;
 * «recuperar vectores», «recuperar texto» y «recuperar hibrido», lo que
 * devuelve ese recuperador para cada pregunta.
 */
@Component
@Profile("ingesta")
public class IngestaDemo implements CommandLineRunner {

    static final Locale ES = Locale.of("es", "ES");

    /** Sección, número de fragmento, caracteres y tokens de jtokkit. */
    static final String FRAGMENTO = "  %-31s %10s %10s %7s";

    /** Puesto, la medida y de dónde sale el fragmento. */
    static final String RESULTADO = "%3s  %10s  %s%n";

    private final Ingesta ingesta;
    private final VectorStore almacen;
    private final EmbeddingModel modelo;
    private final JdbcClient jdbc;
    private final JTokkitTokenCountEstimator jtokkit =
        new JTokkitTokenCountEstimator();
    private final int tamano;
    private final int solape;
    private final int topK;
    private final String filtro;

    public IngestaDemo(Ingesta ingesta, VectorStore almacen,
            EmbeddingModel modelo, JdbcClient jdbc,
            @Value("${asistente.ingesta.tamano-fragmento}") int tamano,
            @Value("${asistente.ingesta.solape}") int solape,
            @Value("${asistente.vectores.top-k:5}") int topK,
            @Value("${asistente.vectores.filtro:}") String filtro) {
        this.ingesta = ingesta;
        this.almacen = almacen;
        this.modelo = modelo;
        this.jdbc = jdbc;
        this.tamano = tamano;
        this.solape = solape;
        this.topK = topK;
        this.filtro = filtro;
    }

    @Override
    public void run(String... args) throws IOException {
        // Spring Boot pasa también las opciones, como la del perfil.
        List<String> argumentos = Arrays.stream(args)
            .filter(a -> !a.startsWith("--"))
            .toList();
        String orden = argumentos.isEmpty() ? "leer" : argumentos.getFirst();
        List<String> resto = argumentos.stream().skip(1).toList();
        switch (orden) {
            case "leer" -> leer();
            case "trocear" -> trocear(false, resto);
            case "medir" -> trocear(true, resto);
            case "ingerir" -> ingerir();
            case "buscar" -> resto.forEach(this::buscar);
            case "recuperar" -> recuperar(resto.getFirst(),
                resto.subList(1, resto.size()));
            default -> System.out.println("Orden desconocida: «" + orden
                + "». Las órdenes son trocear, medir, ingerir, buscar y"
                + " recuperar; sin ninguna, leer.");
        }
    }

    void leer() throws IOException {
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

    void trocear(boolean medir, List<String> fuentes) throws IOException {
        List<Document> documentos = ingesta.leer();
        List<Document> fragmentos = ingesta.trocear(documentos);
        var conJtokkit = new IntSummaryStatistics();
        var conModelo = new IntSummaryStatistics();
        System.out.printf(ES, "%d fragmentos de %d documentos (tamaño %d,"
            + " solape %d)%n", fragmentos.size(), documentos.size(), tamano,
            solape);
        // Una línea por fuente y debajo sus fragmentos; tokens de jtokkit
        // y, con «medir», los del modelo de embeddings.
        System.out.printf(FRAGMENTO + (medir ? " %7s" : "") + "%n",
            "seccion", "fragmento", "caracteres", "jtokkit", "modelo");
        Object fuente = null;
        for (Document f : fragmentos) {
            Map<String, Object> m = f.getMetadata();
            if (!m.get("fuente").equals(fuente)) {
                fuente = m.get("fuente");
                System.out.println(fuente);
            }
            int tokens = jtokkit.estimate(f.getText());
            conJtokkit.accept(tokens);
            String linea = String.format(ES, FRAGMENTO, m.get("seccion"),
                ((int) m.get("chunk_index") + 1) + "/" + m.get("total_chunks"),
                f.getText().length(), tokens);
            if (medir) {
                int delModelo = modelo.call(new EmbeddingRequest(
                    List.of(f.getText()), EmbeddingOptions.builder().build()))
                    .getMetadata().getUsage().getPromptTokens();
                conModelo.accept(delModelo);
                linea += String.format(ES, " %7d", delModelo);
            }
            System.out.println(linea);
        }
        resumen("jtokkit (cl100k_base)", conJtokkit);
        if (medir) {
            resumen("del modelo de embeddings", conModelo);
            System.out.printf(ES, "Tokens del modelo por cada token de"
                + " jtokkit: %.2f%n",
                (double) conModelo.getSum() / conJtokkit.getSum());
        }
        for (Document f : fragmentos) {
            if (fuentes.contains(f.getMetadata().get("fuente"))) {
                System.out.printf(ES, "%n%s, %s, %d/%d:%n«%s»%n",
                    f.getMetadata().get("fuente"),
                    f.getMetadata().get("seccion"),
                    (int) f.getMetadata().get("chunk_index") + 1,
                    f.getMetadata().get("total_chunks"), f.getText());
            }
        }
    }

    static void resumen(String que, IntSummaryStatistics tokens) {
        System.out.printf(ES, "Tokens %s: mínimo %d, máximo %d, media %.1f,"
            + " total %d%n", que, tokens.getMin(), tokens.getMax(),
            tokens.getAverage(), tokens.getSum());
    }

    void ingerir() throws IOException {
        Ingesta.Resultado resultado = ingesta.ingerir();
        System.out.printf(ES, "Ingeridos %d documentos en %d fragmentos%n",
            resultado.documentos(), resultado.fragmentos());
    }

    void buscar(String pregunta) {
        SearchRequest peticion = SearchRequest.builder()
            .query(pregunta)
            .topK(topK)
            .filterExpression(filtro.isBlank() ? null : filtro)
            .build();
        if (peticion.hasFilterExpression()) {
            Filter.Expression e = peticion.getFilterExpression();
            System.out.println("Expresión de filtro: " + filtro);
            System.out.println("  " + e.type() + " " + e.left() + " "
                + e.right());
        }
        List<Document> encontrados = almacen.similaritySearch(peticion);
        System.out.printf(ES, "«%s»%n  topK %d: la búsqueda devuelve %d%n",
            pregunta, topK, encontrados.size());
        System.out.printf(RESULTADO, "#", "distancia", "fuente · seccion");
        int puesto = 1;
        for (Document d : encontrados) {
            Map<String, Object> m = d.getMetadata();
            System.out.printf(RESULTADO, puesto++, String.format(ES, "%.4f",
                ((Number) m.get("distance")).doubleValue()),
                m.get("fuente") + " · " + m.get("seccion"));
            System.out.printf(ES, "     «%s»%n", inicio(d.getText()));
        }
    }

    void recuperar(String cual, List<String> preguntas) {
        DocumentRetriever recuperador = switch (cual) {
            case "vectores" -> VectorStoreDocumentRetriever.builder()
                .vectorStore(almacen)
                .topK(topK)
                .build();
            case "texto" -> new RecuperadorTextoCompleto(jdbc, topK);
            case "hibrido" -> RecuperadorHibrido.vectoresYTextoCompleto(
                almacen, jdbc, 2 * topK, topK);
            default -> throw new IllegalArgumentException("Recuperador"
                + " desconocido: «" + cual + "». Son vectores, texto e"
                + " hibrido.");
        };
        for (String pregunta : preguntas) {
            List<Document> recuperados =
                recuperador.retrieve(new Query(pregunta));
            System.out.printf(ES, "«%s»%n  %s, topK %d: devuelve %d%n",
                pregunta, cual, topK, recuperados.size());
            // La puntuación es el score del Document: la similitud con los
            // vectores, ts_rank con el texto completo y la suma de la
            // fusión con la búsqueda híbrida.
            System.out.printf(RESULTADO, "#", "puntuación",
                "fuente · seccion");
            int puesto = 1;
            for (Document d : recuperados) {
                Map<String, Object> m = d.getMetadata();
                System.out.printf(RESULTADO, puesto++,
                    String.format(ES, "%.4f", d.getScore()),
                    m.get("fuente") + " · " + m.get("seccion"));
                System.out.printf(ES, "     «%s»%n", inicio(d.getText()));
            }
        }
    }

    /** El principio del texto, sin las líneas de título. */
    static String inicio(String texto) {
        String cuerpo = texto.lines()
            .filter(l -> !l.startsWith("#") && !l.isBlank())
            .reduce((a, b) -> a + " " + b)
            .orElse("");
        return cuerpo.length() <= 70 ? cuerpo : cuerpo.substring(0, 70) + "…";
    }
}
