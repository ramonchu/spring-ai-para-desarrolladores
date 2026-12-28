package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.io.UnsupportedEncodingException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.web.servlet.assertj.MockMvcTester;
import org.springframework.test.web.servlet.assertj.MvcTestResult;

import com.ejemplo.catalogo.PostgresDePrueba;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Las métricas que publica /actuator/metrics, sin red: con ModeloFalso y
 * EmbeddingsFalsos en lugar de los modelos, el PostgreSQL de
 * Testcontainers y la aplicación entera detrás de MockMvc.
 * Cada prueba deja lo que ha visto en target/cap18/.
 */
@SpringBootTest(properties =
    "asistente.registro-salidas.carpeta=target/cap18/salidas")
@AutoConfigureMockMvc
@Import({PostgresDePrueba.class, Cap18Test.ConFalsos.class})
class Cap18Test {

    static final String NO_LO_SE = """
        {"texto": "No lo sé.", "citas": []}""";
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

    // Las preguntas del juego no recuperan nada: «No lo sé», en JSON.
    static final ModeloFalso MODELO = new ModeloFalso(NO_LO_SE);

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
            Map<String, float[]> vectores = new HashMap<>();
            for (String pregunta : preguntasDelJuego(carpeta)) {
                vectores.put(pregunta, vector(0, 1, 0));
            }
            return new EmbeddingsFalsos(vectores);
        }
    }

    @Autowired
    MockMvcTester mvc;
    @Value("${asistente.documentos.carpeta}")
    String carpeta;

    @BeforeEach
    void carpeta() throws IOException {
        Files.createDirectories(INFORMES);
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
}
