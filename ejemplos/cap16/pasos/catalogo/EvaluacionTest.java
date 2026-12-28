package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.TestInstance;
import org.junit.jupiter.api.TestMethodOrder;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.evaluation.RelevancyEvaluator;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.document.Document;
import org.springframework.ai.evaluation.EvaluationRequest;
import org.springframework.ai.evaluation.EvaluationResponse;
import org.springframework.ai.evaluation.Evaluator;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;

import jakarta.validation.ConstraintViolationException;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * La evaluación con el juego de casos de casos.json, por familias: las
 * fichas de los diez correos, las treinta preguntas sobre los documentos
 * y las diez peticiones con herramientas. Lo que se comprueba sin juez va
 * en Comprobaciones; las respuestas a las preguntas las juzga además el
 * segundo modelo con RelevancyEvaluator. Cada caso pasa la prueba si la
 * salida tiene la forma que se espera; lo que acierta o falla va al
 * informe de la evaluación, en target/evaluacion/. Llama a los modelos:
 * solo corre con -Dgroups=evaluacion, y una familia sola con
 * -Dtest='EvaluacionTest#fichas'.
 */
// El origen del juez responde 429 a ráfagas (fleet_capacity_exhausted,
// con Retry-After de 1 s): diez reintentos, que se pueden esperar porque
// nadie espera una evaluación. La propiedad es del modelo de chat del
// contexto, no del juez: vale también para las llamadas al modelo del libro.
@SpringBootTest(properties = "spring.ai.openai.chat.max-retries=10")
@Import(PostgresDePrueba.class)
@Tag("evaluacion")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class EvaluacionTest {

    /** El juez: el segundo modelo del libro, por su identificador :free. */
    static final String JUEZ = "particle-ai/particle-1:free";

    record Casos(List<CasoFicha> fichas, List<CasoPregunta> preguntas,
            List<CasoHerramienta> herramientas) {
    }

    record CasoFicha(String id, String correo, FichaProducto esperada) {

        @Override
        public String toString() {
            return id + " " + correo;
        }
    }

    record CasoPregunta(String id, String pregunta, String documento,
            String seccion, String frase) {

        @Override
        public String toString() {
            return id + " " + pregunta;
        }
    }

    record CasoHerramienta(String id, String peticion, String herramienta,
            Map<String, JsonNode> argumentos) {

        @Override
        public String toString() {
            return id + " " + peticion;
        }
    }

    @Value("${asistente.documentos.carpeta}")
    String carpeta;
    @Value("${spring.ai.openai.chat.model}")
    String modelo;
    @Value("${spring.ai.openai.base-url}")
    String direccionBase;
    @Autowired
    FichasService fichas;
    @Autowired
    DocumentosService documentos;
    @Autowired
    PeticionesService peticiones;
    @Autowired
    Ingesta ingesta;
    @Autowired
    ChatClient.Builder paraElJuez;

    Casos casos;
    InformeEvaluacion informe;
    TextoDelJuez textoDelJuez;
    Evaluator juez;
    boolean ingerido;

    /** El juego de casos, leído una vez: con PER_CLASS, sin static. */
    Casos casos() throws IOException {
        if (casos == null) {
            casos = JsonMapper.shared().readValue(
                Path.of(carpeta, "casos.json").toFile(), Casos.class);
        }
        return casos;
    }

    List<CasoFicha> casosDeFichas() throws IOException {
        return casos().fichas();
    }

    List<CasoPregunta> casosDePreguntas() throws IOException {
        return casos().preguntas();
    }

    List<CasoHerramienta> casosDeHerramientas() throws IOException {
        return casos().herramientas();
    }

    @BeforeAll
    void preparar() {
        var lista = new ListaModelos(direccionBase);
        informe = new InformeEvaluacion(List.of(
            "Modelo pedido: " + modelo + ";",
            "  identificador fechado: "
                + lista.fechado(modelo).orElse("no está en la lista"),
            "Juez: RelevancyEvaluator con " + JUEZ + ";",
            "  identificador fechado: "
                + lista.fechado(JUEZ).orElse("no está en la lista"),
            "Juego de casos: " + Path.of(carpeta, "casos.json")));
        textoDelJuez = new TextoDelJuez();
        juez = new RelevancyEvaluator(paraElJuez
            .defaultOptions(ChatOptions.builder().model(JUEZ))
            .defaultAdvisors(textoDelJuez)
            .defaultAdvisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "juez")));
    }

    @Order(1)
    @ParameterizedTest
    @MethodSource("casosDeFichas")
    void fichas(CasoFicha caso) throws IOException {
        String correo = Files.readString(
            Path.of(carpeta, "correos", caso.correo()));
        FichaProducto ficha;
        try {
            ficha = fichas.extraer(correo);
        } catch (ConstraintViolationException e) {
            String errores = e.getConstraintViolations().stream()
                .map(v -> v.getPropertyPath() + ": " + v.getMessage())
                .sorted()
                .reduce((a, b) -> a + "; " + b).orElse("");
            sinFicha(caso, "no pasa la validación", errores);
            throw e;
        } catch (JacksonException e) {
            sinFicha(caso, "no es una ficha", e.getOriginalMessage());
            throw e;
        }
        informe.ficha(caso.id(), new InformeEvaluacion.Ficha(caso.correo(),
            Comprobaciones.campos(caso.esperada(), ficha), null));
        informe.detalle(caso.id(), "ficha: "
            + JsonMapper.shared().writeValueAsString(ficha));
    }

    void sinFicha(CasoFicha caso, String motivo, String detalle) {
        informe.ficha(caso.id(),
            new InformeEvaluacion.Ficha(caso.correo(), null, motivo));
        informe.detalle(caso.id(), "sin ficha, " + motivo + ": " + detalle);
    }

    @Order(2)
    @ParameterizedTest
    @MethodSource("casosDePreguntas")
    void preguntas(CasoPregunta caso) throws IOException {
        if (!ingerido) {
            ingesta.ingerir();
            ingerido = true;
        }
        DocumentosService.Contestada contestada;
        try {
            contestada = documentos.contestar(caso.pregunta(), null);
        } catch (JacksonException e) {
            informe.pregunta(caso.id(), new InformeEvaluacion.Pregunta(0,
                null, "no es texto y citas", null, null));
            informe.detalle(caso.id(), "sin respuesta: "
                + e.getOriginalMessage());
            throw e;
        }
        Respuesta respuesta = contestada.respuesta();
        List<Document> recuperados = contestada.recuperados();
        int puesto = InformeRecuperacion.puesto(recuperados, caso.frase());
        var citas = Comprobaciones.citas(respuesta, recuperados,
            caso.documento(), caso.seccion());
        informe.detalle(caso.id(), "pregunta: " + caso.pregunta());
        informe.detalle(caso.id(), "recuperados: " + recuperados.stream()
            .map(f -> Cita.de(f).fuente() + " · " + Cita.de(f).seccion())
            .toList());
        informe.detalle(caso.id(), "respuesta: "
            + enUnaLinea(respuesta.texto()));
        informe.detalle(caso.id(), "citas: " + respuesta.citas().stream()
            .map(c -> c.fuente() + " · " + c.seccion()).toList());

        Boolean pasa = null;
        String texto = null;
        try {
            EvaluationResponse veredicto = juez.evaluate(new EvaluationRequest(
                caso.pregunta(), recuperados, respuesta.texto()));
            pasa = veredicto.isPass();
            texto = textoDelJuez.ultimo();
            informe.detalle(caso.id(), "juez: isPass() " + veredicto.isPass()
                + ", getScore() " + veredicto.getScore()
                + ", getFeedback() «" + veredicto.getFeedback() + "»");
            informe.detalle(caso.id(), "texto del juez: «" + texto + "»");
        } catch (RuntimeException e) {
            informe.detalle(caso.id(), "juez sin veredicto: "
                + e.getClass().getSimpleName() + ": " + e.getMessage());
        }
        informe.pregunta(caso.id(), new InformeEvaluacion.Pregunta(puesto,
            citas, null, pasa, texto));

        assertThat(respuesta.texto()).isNotBlank();
    }

    @Order(3)
    @ParameterizedTest
    @MethodSource("casosDeHerramientas")
    void herramientas(CasoHerramienta caso) {
        RespuestaPeticion respuesta;
        try {
            respuesta = peticiones.responder(caso.peticion(), "lucia.ferrer");
        } catch (RuntimeException e) {
            informe.herramienta(caso.id(), new InformeEvaluacion.Herramienta(
                false, List.of(), e.getClass().getSimpleName()));
            informe.detalle(caso.id(), "error: " + e.getMessage());
            throw e;
        }
        List<String> pedidas = new ArrayList<>();
        for (RespuestaPeticion.Llamada l : respuesta.llamadas()) {
            pedidas.add(l.herramienta());
            informe.detalle(caso.id(), "pedida: " + l.herramienta() + " "
                + l.argumentos());
        }
        boolean acierta = Comprobaciones.herramienta(caso.peticion(),
            caso.herramienta(), caso.argumentos(), respuesta.llamadas());
        informe.herramienta(caso.id(),
            new InformeEvaluacion.Herramienta(acierta, pedidas, null));
        informe.detalle(caso.id(), "esperada: " + caso.herramienta() + " "
            + JsonMapper.shared().writeValueAsString(caso.argumentos()));
        informe.detalle(caso.id(), "respuesta: "
            + enUnaLinea(respuesta.texto()));

        assertThat(respuesta.texto()).isNotBlank();
    }

    /** Los saltos de línea, como \n: una respuesta, una línea del detalle. */
    static String enUnaLinea(String texto) {
        return texto == null ? "null" : texto.replace("\n", "\\n");
    }

    @AfterAll
    void guardar() throws IOException {
        informe.guardar(Path.of("target", "evaluacion"));
    }
}
