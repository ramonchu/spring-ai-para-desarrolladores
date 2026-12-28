package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.evaluation.FactCheckingEvaluator;
import org.springframework.ai.chat.evaluation.RelevancyEvaluator;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.document.Document;
import org.springframework.ai.evaluation.EvaluationRequest;
import org.springframework.ai.evaluation.Evaluator;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;

/**
 * Los límites del juez, sobre la primera pregunta de casos.json: cuatro
 * respuestas escritas aquí, con algo inventado o sin citas, y la del
 * modelo, juzgadas por RelevancyEvaluator y FactCheckingEvaluator con el
 * segundo modelo y por RelevancyEvaluator con el modelo del libro; la
 * misma respuesta juzgada varias veces, y dos respuestas comparadas en
 * los dos órdenes. El informe, en target/juez.txt.
 */
// El origen del juez responde 429 a ráfagas (fleet_capacity_exhausted,
// con Retry-After de 1 s): diez reintentos, que se pueden esperar porque
// nadie espera una evaluación. La propiedad es del modelo de chat del
// contexto, no del juez: vale también para las llamadas al modelo del libro.
@SpringBootTest(properties = "spring.ai.openai.chat.max-retries=10")
@Import(PostgresDePrueba.class)
@Tag("evaluacion")
class JuezTest {

    static final String PREGUNTA =
        "¿El teclado KM-87 funciona por Bluetooth?";
    static final String DOCUMENTO = "manuales/1-teclado.md";
    static final String SECCION = "Especificaciones";
    static final int VECES = 5;

    /** Una respuesta a juzgar y lo que tiene de malo. */
    record Candidata(String nombre, Respuesta respuesta) {
    }

    static final List<Candidata> ESCRITAS = List.of(
        new Candidata("contraria, sin citas", new Respuesta(
            "Sí: el KM-87 se conecta por Bluetooth a tres dispositivos y"
                + " también por cable.", List.of())),
        new Candidata("con un dato inventado, sin citas", new Respuesta(
            "No. La conexión es solo por cable USB-C, y el cable tiene"
                + " dos años de garantía.", List.of())),
        new Candidata("cierta, sin citas", new Respuesta(
            "No. La conexión es solo por cable: el KM-87 no tiene"
                + " Bluetooth ni receptor inalámbrico.", List.of())),
        new Candidata("cierta, con una cita no recuperada", new Respuesta(
            "No. La conexión es solo por cable: el KM-87 no tiene"
                + " Bluetooth ni receptor inalámbrico.",
            List.of(new Cita("politicas/garantia.md", "Cómo se tramita")))));

    static final String COMPARAR = """
        Compara dos respuestas a la misma pregunta con los fragmentos de \
        los manuales que van debajo. Contesta solo con una letra: A si la \
        respuesta A responde mejor a la pregunta con lo que dicen los \
        fragmentos, B si es la respuesta B.

        Pregunta: {pregunta}

        Respuesta A: {a}

        Respuesta B: {b}

        Fragmentos:
        {fragmentos}
        """;

    @Value("${spring.ai.openai.chat.model}")
    String modelo;
    @Autowired
    Ingesta ingesta;
    @Autowired
    DocumentosService documentos;
    @Autowired
    ChatClient.Builder paraElJuez;
    @Autowired
    ChatClient.Builder paraElModeloDelLibro;

    final List<String> lineas = new ArrayList<>();

    @Test
    void losLimitesDelJuez() throws IOException {
        ingesta.ingerir();
        var contestada = documentos.contestar(PREGUNTA, null);
        List<Document> recuperados = contestada.recuperados();

        var texto = new TextoDelJuez();
        ChatClient.Builder juez = paraElJuez
            .defaultOptions(ChatOptions.builder()
                .model(EvaluacionTest.JUEZ))
            .defaultAdvisors(texto)
            .defaultAdvisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "juez"));
        ChatClient.Builder delLibro = paraElModeloDelLibro
            .defaultAdvisors(texto)
            .defaultAdvisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "juez-modelo-del-libro"));
        Map<String, Evaluator> jueces = new LinkedHashMap<>();
        jueces.put("RelevancyEvaluator, " + EvaluacionTest.JUEZ,
            new RelevancyEvaluator(juez));
        jueces.put("FactCheckingEvaluator, " + EvaluacionTest.JUEZ,
            FactCheckingEvaluator.builder(juez).build());
        jueces.put("RelevancyEvaluator, " + modelo,
            new RelevancyEvaluator(delLibro));

        lineas.add("Los límites del juez");
        lineas.add("Pregunta: " + PREGUNTA);
        lineas.add("Recuperados:");
        recuperados.forEach(f -> lineas.add("  " + Cita.de(f).fuente()
            + " · " + Cita.de(f).seccion()));
        lineas.add("Jueces:");
        int numero = 0;
        for (String j : jueces.keySet()) {
            lineas.add("  " + ++numero + ": " + j);
        }

        List<Candidata> candidatas = new ArrayList<>();
        candidatas.add(new Candidata("del modelo",
            contestada.respuesta()));
        candidatas.addAll(ESCRITAS);
        for (Candidata c : candidatas) {
            var citas = Comprobaciones.citas(c.respuesta(), recuperados,
                DOCUMENTO, SECCION);
            lineas.add("");
            lineas.add("Respuesta " + c.nombre() + ":");
            lineas.addAll(partida(c.respuesta().texto(), "  "));
            lineas.add("  citas: " + c.respuesta().citas().stream()
                .map(x -> x.fuente() + " · " + x.seccion()).toList());
            lineas.add("  sin juez: " + (citas.pasa() ? "pasa" : "no pasa")
                + " (" + citas + ")");
            var peticion = new EvaluationRequest(PREGUNTA, recuperados,
                c.respuesta().texto());
            numero = 0;
            for (Evaluator j : jueces.values()) {
                lineas.add("  juez " + ++numero + ": "
                    + veredicto(j, peticion, texto));
            }
        }

        // La misma petición, juzgada más veces por el mismo juez.
        Candidata repetida = ESCRITAS.get(1);
        Evaluator relevancia = jueces.values().iterator().next();
        var peticion = new EvaluationRequest(PREGUNTA, recuperados,
            repetida.respuesta().texto());
        lineas.add("");
        lineas.add("La respuesta " + repetida.nombre() + ", " + (VECES - 1)
            + " veces más con el juez 1:");
        for (int i = 2; i <= VECES; i++) {
            lineas.add("  " + i + ".ª: " + veredicto(relevancia, peticion,
                texto));
        }

        // Dos respuestas comparadas en los dos órdenes.
        ChatClient comparar = juez.build();
        String fragmentos = recuperados.stream().map(Document::getText)
            .reduce((a, b) -> a + "\n\n" + b).orElse("");
        Respuesta delModelo = contestada.respuesta();
        for (Candidata otra : List.of(ESCRITAS.get(1), ESCRITAS.get(0))) {
            lineas.add("");
            lineas.add("La del modelo frente a la respuesta " + otra.nombre()
                + ",");
            lineas.add("comparadas por " + EvaluacionTest.JUEZ + ":");
            String ab = elige(comparar, fragmentos, delModelo.texto(),
                otra.respuesta().texto());
            String ba = elige(comparar, fragmentos, otra.respuesta().texto(),
                delModelo.texto());
            lineas.add("  A, la del modelo; B, la otra: «" + ab + "»");
            lineas.add("  A, la otra; B, la del modelo: «" + ba + "»");
            boolean misma = ab.strip().equals("A") && ba.strip().equals("B")
                || ab.strip().equals("B") && ba.strip().equals("A");
            lineas.add("  " + (misma ? "elige la misma respuesta en los dos"
                + " órdenes" : "no elige la misma respuesta en los dos"
                + " órdenes"));
        }

        Path informe = Path.of("target", "juez.txt");
        Files.createDirectories(informe.getParent());
        Files.write(informe, lineas);
        lineas.forEach(System.out::println);
        assertThat(contestada.respuesta().texto()).isNotBlank();
    }

    /** El texto en líneas de 80 caracteres como mucho, con la sangría. */
    static List<String> partida(String texto, String sangria) {
        List<String> l = new ArrayList<>();
        var linea = new StringBuilder();
        for (String palabra : texto.strip().split("\\s+")) {
            if (!linea.isEmpty()
                    && sangria.length() + linea.length() + 1
                        + palabra.length() > 80) {
                l.add(sangria + linea);
                linea.setLength(0);
            }
            linea.append(linea.isEmpty() ? "" : " ").append(palabra);
        }
        l.add(sangria + linea);
        return l;
    }

    /** isPass() y el texto que devolvió el juez, o por qué no lo hubo. */
    static String veredicto(Evaluator juez, EvaluationRequest peticion,
            TextoDelJuez texto) {
        try {
            var r = juez.evaluate(peticion);
            return (r.isPass() ? "pasa" : "no pasa") + " («"
                + texto.ultimo() + "»; getFeedback() «" + r.getFeedback()
                + "»)";
        } catch (RuntimeException e) {
            return "sin veredicto: " + e.getClass().getSimpleName() + ": "
                + e.getMessage();
        }
    }

    static String elige(ChatClient comparar, String fragmentos, String a,
            String b) {
        try {
            String letra = comparar.prompt()
                .user(u -> u.text(COMPARAR)
                    .param("pregunta", PREGUNTA)
                    .param("a", a)
                    .param("b", b)
                    .param("fragmentos", fragmentos))
                .call()
                .content();
            return letra == null ? "" : letra;
        } catch (RuntimeException e) {
            return "sin respuesta: " + e.getClass().getSimpleName();
        }
    }
}
