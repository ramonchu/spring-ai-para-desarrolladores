package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.io.UnsupportedEncodingException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.assertj.MockMvcTester;
import org.springframework.test.web.servlet.assertj.MvcTestResult;

import com.ejemplo.catalogo.PostgresDePrueba;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Las métricas que publica /actuator/metrics y la respuesta por partes,
 * sin red: con ModeloFalso y EmbeddingsFalsos en lugar de los modelos, el
 * PostgreSQL de Testcontainers y la aplicación entera detrás de MockMvc.
 * Cada prueba deja lo que ha visto en target/cap18/.
 */
@SpringBootTest(properties =
    "asistente.registro-salidas.carpeta=target/cap18/salidas")
@AutoConfigureMockMvc
@Import({PostgresDePrueba.class, Cap18Test.ConFalsos.class})
class Cap18Test {

    // Un manual inventado. Las preguntas que van con él están junto a su
    // fragmento; las del juego de casos, lejos de todo.
    static final String MANUAL = """
        # Teclado de prueba

        ## Especificaciones

        No tiene Bluetooth.""";
    static final String PREGUNTA = "¿El teclado de prueba tiene Bluetooth?";
    static final String CON_DNI =
        "Soy el cliente 00000000T. ¿El teclado de prueba tiene Bluetooth?";
    static final String ENMASCARADA =
        "Soy el cliente [DNI]. ¿El teclado de prueba tiene Bluetooth?";
    static final String SEGUIMIENTO = "¿Y la garantía?";
    static final String RESPUESTA = "El teclado de prueba no tiene Bluetooth.";
    static final String NO_LO_SE = """
        {"texto": "No lo sé.", "citas": []}""";
    static final String ULTIMO = "Último mensaje: ";
    static final Path INFORMES = Path.of("target", "cap18");

    /** El texto de las treinta preguntas de casos.json. */
    static List<String> preguntasDelJuego(String carpeta) throws IOException {
        JsonNode casos = JsonMapper.shared()
            .readTree(Path.of(carpeta, "casos.json").toFile());
        List<String> preguntas = new ArrayList<>();
        casos.get("preguntas").forEach(p -> preguntas.add(
            p.get("pregunta").asString()));
        return preguntas;
    }

    // A la reescritura le devuelve el último mensaje tal cual; sin
    // fragmentos, «No lo sé» en JSON; con ellos, RESPUESTA en texto, la
    // que se pide por partes.
    static final ModeloFalso MODELO = new ModeloFalso(prompt -> {
        String texto = prompt.getUserMessage().getText();
        if (texto.startsWith("Reescribe el último mensaje")) {
            return texto.substring(texto.lastIndexOf(ULTIMO)
                + ULTIMO.length()).strip();
        }
        return texto.startsWith("Ningún fragmento") ? NO_LO_SE : RESPUESTA;
    });

    @TestConfiguration(proxyBeanMethods = false)
    static class ConFalsos {

        @Bean
        @Primary
        ChatModel modeloFalso() {
            return MODELO;
        }

        @Bean
        @Primary
        EmbeddingsFalsos embeddingsFalsos(
                @Value("${asistente.documentos.carpeta}") String carpeta)
                throws IOException {
            Map<String, float[]> vectores = new HashMap<>(Map.of(
                MANUAL, vector(1, 0, 0),
                PREGUNTA, vector(1, 0, 0),
                CON_DNI, vector(1, 0, 0),
                ENMASCARADA, vector(1, 0, 0),
                SEGUIMIENTO, vector(1, 0, 0)));
            for (String pregunta : preguntasDelJuego(carpeta)) {
                vectores.put(pregunta, vector(0, 1, 0));
            }
            return new EmbeddingsFalsos(vectores);
        }
    }

    @Autowired
    MockMvcTester mvc;
    @Autowired
    VectorStore almacen;
    @Autowired
    RegistroSalidasAdvisor registroSalidas;
    @Autowired
    LimitePorMinuto limite;
    @Value("${asistente.documentos.carpeta}")
    String carpeta;
    @Value("${asistente.registro-salidas.carpeta}")
    String salidas;

    List<Document> fragmentos = List.of(
        new Document(MANUAL, Map.of("fuente", "manuales/9-teclado.md",
            "seccion", "Especificaciones", "producto_id", 1)));

    @BeforeEach
    void guardar() throws IOException {
        almacen.add(fragmentos);
        Files.createDirectories(INFORMES);
    }

    @AfterEach
    void borrar() {
        almacen.delete(fragmentos.stream().map(Document::getId).toList());
    }

    static JsonNode json(MvcTestResult resultado) {
        try {
            return JsonMapper.shared().readTree(
                resultado.getResponse().getContentAsString());
        } catch (UnsupportedEncodingException e) {
            throw new IllegalStateException(e);
        }
    }

    JsonNode metrica(String nombre) {
        return json(mvc.get().uri("/actuator/metrics/{nombre}", nombre)
            .exchange());
    }

    List<String> nombres() {
        List<String> nombres = new ArrayList<>();
        json(mvc.get().uri("/actuator/metrics").exchange()).get("names")
            .forEach(n -> nombres.add(n.asString()));
        return nombres;
    }

    @Test
    void lasObservacionesDeSpringAiSalenEnActuator() throws IOException {
        assertThat(mvc.get().uri("/asistente/documentos")
            .param("pregunta", preguntasDelJuego(carpeta).getFirst()))
            .hasStatusOk();

        List<String> deSpringAi = nombres().stream()
            .filter(n -> n.startsWith("spring.ai") || n.startsWith("gen_ai")
                || n.startsWith("db.vector"))
            .toList();
        List<String> informe = new ArrayList<>();
        informe.add("Métricas de Spring AI tras una pregunta, con ModeloFalso"
            + " y EmbeddingsFalsos:");
        for (String nombre : deSpringAi) {
            informe.add("  " + nombre);
            metrica(nombre).get("availableTags").forEach(t -> {
                String linea = "    " + t.get("tag").asString() + ": "
                    + t.get("values");
                if (linea.length() <= 80) {
                    informe.add(linea);
                } else {  // un valor por línea, para no pasar de 80
                    informe.add("    " + t.get("tag").asString() + ":");
                    t.get("values").forEach(v -> informe.add("      " + v));
                }
            });
        }
        Files.write(INFORMES.resolve("observaciones.txt"), informe);

        assertThat(deSpringAi).contains("spring.ai.chat.client",
            "spring.ai.advisor", "db.vector.client.operation");
    }

    /**
     * Las treinta preguntas del juego de casos, de diez en diez: tras cada
     * bloque, las etiquetas con más valores distintos de cada métrica. Una
     * etiqueta con el texto de la pregunta tiene un valor por pregunta, y
     * cada valor es una serie más en memoria.
     */
    @Test
    void ningunaEtiquetaLlevaLaPregunta() throws IOException {
        List<String> preguntas = preguntasDelJuego(carpeta);
        List<String> informe = new ArrayList<>();
        Map<String, Integer> valores = Map.of();
        for (int i = 0; i < preguntas.size(); i++) {
            assertThat(mvc.get().uri("/asistente/documentos")
                .param("pregunta", preguntas.get(i))).hasStatusOk();
            if ((i + 1) % 10 == 0) {
                valores = valoresPorEtiqueta();
                informe.add("Tras " + (i + 1) + " preguntas, las etiquetas"
                    + " con más valores:");
                valores.entrySet().stream()
                    .sorted(Map.Entry.<String, Integer>comparingByValue()
                        .reversed())
                    .limit(3)
                    .forEach(e -> informe.add("  " + e.getKey() + ": "
                        + e.getValue() + " valores"));
            }
        }
        List<String> conPregunta = etiquetasConUnaPregunta(preguntas);
        informe.add("Etiquetas con el texto de una pregunta: "
            + (conPregunta.isEmpty() ? "ninguna" : conPregunta));
        Files.write(INFORMES.resolve("cardinalidad.txt"), informe);

        assertThat(conPregunta).isEmpty();
    }

    /** De cada métrica y etiqueta («métrica · etiqueta»), sus valores. */
    Map<String, Integer> valoresPorEtiqueta() {
        Map<String, Integer> valores = new TreeMap<>();
        for (String nombre : nombres()) {
            metrica(nombre).get("availableTags").forEach(t -> valores.put(
                nombre + " · " + t.get("tag").asString(),
                t.get("values").size()));
        }
        return valores;
    }

    List<String> etiquetasConUnaPregunta(List<String> preguntas) {
        List<String> encontradas = new ArrayList<>();
        for (String nombre : nombres()) {
            metrica(nombre).get("availableTags").forEach(t -> {
                for (JsonNode v : t.get("values")) {
                    if (preguntas.contains(v.asString())) {
                        encontradas.add(nombre + " · "
                            + t.get("tag").asString());
                        return;
                    }
                }
            });
        }
        return encontradas;
    }

    @Test
    void laRespuestaLlegaPorPartes() throws IOException {
        MvcTestResult resultado = mvc.get()
            .uri("/asistente/conversaciones/{id}/stream", uuid())
            .param("mensaje", PREGUNTA).exchange();
        String cuerpo = resultado.getResponse().getContentAsString();
        List<String> partes = new ArrayList<>();
        for (String evento : cuerpo.split("\n\n")) {
            if (evento.startsWith("data:")) {
                // El espacio tras «data:» no es de la parte (eventos del
                // servidor, el formato de text/event-stream).
                partes.add(evento.substring("data:".length())
                    .replaceFirst("^ ", ""));
            }
        }
        Files.write(INFORMES.resolve("por-partes.txt"), List.of(
            "Content-Type: " + resultado.getResponse().getContentType(),
            "Eventos: " + partes.size(),
            "Cuerpo:", cuerpo));

        assertThat(resultado).hasStatusOk();
        assertThat(resultado.getResponse().getContentType())
            .startsWith(MediaType.TEXT_EVENT_STREAM_VALUE);
        assertThat(partes).hasSize(RESPUESTA.split(" ").length);
        assertThat(String.join("", partes)).isEqualTo(RESPUESTA);
    }

    /**
     * En la llamada por partes, la cadena solo lleva los StreamAdvisor. El
     * DNI del primer mensaje no debe llegar a la memoria ni, con ella, al
     * modelo en el segundo; el registro de salidas guarda las dos llamadas,
     * con la respuesta entera.
     */
    @Test
    void enElFlujoActuanLosAdvisorsPropios() throws IOException {
        long desde = System.currentTimeMillis();
        String id = uuid();
        porPartes(id, CON_DNI);
        porPartes(id, SEGUIMIENTO);

        List<String> alModelo = MODELO.ultimoPrompt().getInstructions()
            .stream().map(Message::getText).toList();
        List<String> guardadas = Comprobaciones.guardadasDesde(
            Path.of(salidas), desde).stream()
            .filter(g -> g.contains("\"etiqueta\" : \"por-partes\""))
            .toList();
        Files.write(INFORMES.resolve("advisors-en-el-flujo.txt"), List.of(
            "Mensajes del segundo turno al modelo: " + alModelo.size(),
            "Con 00000000T: " + alModelo.stream()
                .filter(m -> m.contains("00000000T")).count(),
            "Con [DNI]: " + alModelo.stream()
                .filter(m -> m.contains("[DNI]")).count(),
            "Salidas del registro con la etiqueta por-partes: "
                + guardadas.size(),
            "Con la respuesta entera: " + guardadas.stream()
                .filter(g -> g.contains("\"respuesta\" : \"" + RESPUESTA))
                .count()));

        assertThat(String.join("\n", alModelo)).doesNotContain("00000000T")
            .contains("[DNI]");
        assertThat(guardadas).hasSize(2).allSatisfy(g ->
            assertThat(g).contains("\"respuesta\" : \"" + RESPUESTA + "\""));
    }

    void porPartes(String id, String mensaje) {
        assertThat(mvc.get()
            .uri("/asistente/conversaciones/{id}/stream", id)
            .param("mensaje", mensaje)).hasStatusOk();
    }

    /**
     * Un modelo que tarda 200 ms en cada parte, con los advisors propios
     * que valen para la llamada por partes: la primera parte tiene que
     * llegar mucho antes que la última. Un advisor que junta el flujo antes
     * de pasarlo las entrega todas a la vez, al final.
     */
    @Test
    void laPrimeraParteLlegaAntesQueLaUltima() throws IOException {
        var lento = new ModeloFalso(RESPUESTA)
            .conPausaEntrePartes(Duration.ofMillis(200));
        var chatClient = ChatClient.builder(lento)
            .defaultAdvisors(new EnmascararDatosAdvisor(), registroSalidas,
                limite)
            .build();

        long inicio = System.nanoTime();
        List<Double> llegadas = new ArrayList<>();
        for (String parte : chatClient.prompt().user(PREGUNTA).stream()
                .content().toIterable()) {
            llegadas.add((System.nanoTime() - inicio) / 1e9);
        }
        double primera = llegadas.getFirst();
        double ultima = llegadas.getLast();
        Files.write(INFORMES.resolve("primera-parte.txt"), List.of(
            "Partes: " + llegadas.size() + ", una cada 200 ms",
            String.format(Locale.of("es", "ES"),
                "Primera parte a %.2f s; última a %.2f s", primera, ultima)));

        assertThat(llegadas).hasSize(RESPUESTA.split(" ").length);
        assertThat(primera).isLessThan(ultima / 2);
    }

    static String uuid() {
        return UUID.randomUUID().toString();
    }
}
