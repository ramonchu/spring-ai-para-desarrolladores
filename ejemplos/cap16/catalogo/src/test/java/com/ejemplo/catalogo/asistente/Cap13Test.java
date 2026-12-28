package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static com.ejemplo.catalogo.asistente.Cap12Test.json;
import static com.ejemplo.catalogo.asistente.Cap12Test.pide;
import static com.ejemplo.catalogo.asistente.Cap12Test.resultado;

import java.util.ArrayList;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.UUID;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.ToolCallingAdvisor;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.ToolResponseMessage;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.model.tool.ToolCallConfirmationRequiredException;
import org.springframework.ai.model.tool.ToolCallDecision;
import org.springframework.ai.model.tool.ToolCallDecisions;
import org.springframework.ai.model.tool.ToolCallingChatOptions;
import org.springframework.ai.model.tool.ToolCallingManager;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.ejemplo.catalogo.ProductoRepository;
import com.ejemplo.catalogo.asistente.AltaPendiente.Estado;

import io.micrometer.observation.ObservationRegistry;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap13Test {

    static final String RESPUESTA = "Respuesta fija de ModeloFalso.";
    static final String USUARIO = "lucia.ferrer";
    static final String PETICION = "Da de alta la webcam de este correo.";

    @Autowired
    HerramientasCatalogo herramientas;
    @Autowired
    HerramientasAlta altas;
    @Autowired
    AltasPendientes pendientes;
    @Autowired
    ProductoRepository productos;
    @Autowired
    JdbcClient jdbc;

    /** Una respuesta que pide proponerAlta con esa ficha. */
    static AssistantMessage propone(String nombre, String precio) {
        return pide("proponerAlta", """
            {"ficha": {"nombre": "%s", "precio": %s, "iva": "aparte",
             "unidades": 60, "garantiaMeses": 24}}"""
            .formatted(nombre, precio));
    }

    @BeforeEach
    @AfterEach
    void sinAltas() {
        jdbc.sql("DELETE FROM alta_pendiente").update();
        jdbc.sql("DELETE FROM producto WHERE id > 5").update();
    }

    RespuestaPeticion responder(ModeloFalso modelo) {
        return new PeticionesService(ChatClient.builder(modelo), herramientas,
            altas).responder(PETICION, USUARIO);
    }

    int filas() {
        return jdbc.sql("SELECT count(*) FROM alta_pendiente")
            .query(Integer.class).single();
    }

    @Test
    void sinConfirmacionNoHayFilaEnProducto() {
        var modelo = new ModeloFalso(
            propone("Webcam Full HD 1080p", "45"),
            new AssistantMessage(RESPUESTA));

        RespuestaPeticion respuesta = responder(modelo);

        assertThat(respuesta.texto()).isEqualTo(RESPUESTA);
        assertThat(respuesta.llamadas()).singleElement().satisfies(l ->
            assertThat(l.resultado().get("estado").asString())
                .isEqualTo("pendiente"));
        assertThat(productos.count()).isEqualTo(5);
        var alta = json(resultado(modelo).responseData());
        assertThat(alta.get("estado").asString()).isEqualTo("pendiente");
        UUID id = UUID.fromString(alta.get("id").asString());
        assertThat(pendientes.buscar(id)).hasValueSatisfying(a -> {
            assertThat(a.nombre()).isEqualTo("Webcam Full HD 1080p");
            assertThat(a.solicitante()).isEqualTo(USUARIO);
            assertThat(a.productoId()).isNull();
        });
        // Quién pregunta no está en el esquema que recibe el modelo.
        var esquema = Cap12Test.esquema(
            List.of(ToolCallbacks.from(altas)), "proponerAlta");
        assertThat(esquema.get("properties").propertyNames())
            .containsExactly("ficha");
    }

    @Test
    void laConfirmadaCreaElProductoYLaRechazadaNo() {
        var webcam = new FichaProducto("Webcam Full HD 1080p", 45.0,
            FichaProducto.Iva.aparte, 60, 24);
        var hub = new FichaProducto("Hub USB-C de 7 puertos", 27.3,
            FichaProducto.Iva.aparte, 80, 12);
        UUID primera = UUID.randomUUID();
        UUID segunda = UUID.randomUUID();
        pendientes.guardar(primera, webcam, USUARIO);
        pendientes.guardar(segunda, hub, USUARIO);

        AltaPendiente confirmada = pendientes.confirmar(primera);
        AltaPendiente rechazada = pendientes.rechazar(segunda);

        assertThat(confirmada.estado()).isEqualTo(Estado.confirmada);
        assertThat(productos.findById(confirmada.productoId()))
            .hasValueSatisfying(p ->
                assertThat(p.nombre()).isEqualTo("Webcam Full HD 1080p"));
        assertThat(rechazada.estado()).isEqualTo(Estado.rechazada);
        assertThat(rechazada.productoId()).isNull();
        assertThat(productos.count()).isEqualTo(6);
        assertThatThrownBy(() -> pendientes.confirmar(primera))
            .isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> pendientes.confirmar(UUID.randomUUID()))
            .isInstanceOf(NoSuchElementException.class);
        assertThat(productos.count()).isEqualTo(6);
    }

    @Test
    void unPrecioNegativoVuelveAlModeloYNoDejaFila() {
        var modelo = new ModeloFalso(
            propone("Webcam Full HD 1080p", "-45"),
            new AssistantMessage(RESPUESTA));

        responder(modelo);

        assertThat(resultado(modelo).responseData())
            .isEqualTo("precio: tiene que ser mayor que 0");
        assertThat(filas()).isZero();
    }

    @Test
    void sinPrecioNoSeProponeElAlta() {
        var modelo = new ModeloFalso(
            propone("Altavoz Bluetooth", "null"),
            new AssistantMessage(RESPUESTA));

        responder(modelo);

        assertThat(resultado(modelo).responseData()).isEqualTo(
            "La ficha no tiene precio: sin precio no se propone el alta");
        assertThat(filas()).isZero();
    }

    @Test
    void laMismaAltaDosVecesDejaUnaFila() {
        var modelo = new ModeloFalso(
            propone("Webcam Full HD 1080p", "45"),
            new AssistantMessage(RESPUESTA));
        var otra = new ModeloFalso(
            propone("webcam full HD 1080p ", "45"),
            new AssistantMessage(RESPUESTA));

        responder(modelo);
        responder(otra);

        assertThat(resultado(otra).responseData())
            .isEqualTo(resultado(modelo).responseData());
        assertThat(filas()).isEqualTo(1);
    }

    @Test
    void elLimiteCortaElBucleYNoSaleComoRespuesta() {
        var modelo = new ModeloFalso(
            pide("buscarPorNombre", "{\"texto\": \"webcam\"}"),
            propone("Webcam Full HD 1080p", "45"),
            new AssistantMessage(RESPUESTA));
        // El gestor de la aplicación con max-total-tool-calls=1.
        var bucle = ToolCallingAdvisor.builder().toolCallingManager(
            ToolCallingManager.builder().maxTotalToolCalls(1).build());
        var builder = ChatClient.builder(modelo, ObservationRegistry.NOOP,
            null, null, bucle);
        var peticiones = new PeticionesService(builder, herramientas, altas);

        assertThatThrownBy(() -> peticiones.responder(PETICION, USUARIO))
            .isInstanceOfSatisfying(LimiteDeLlamadas.class, e -> {
                assertThat(e.getMessage()).startsWith(
                    "Total tool call limit (1) exceeded");
                assertThat(e.llamadas()).extracting(
                    RespuestaPeticion.Llamada::herramienta)
                    .containsExactly("buscarPorNombre", "proponerAlta");
            });
        assertThat(modelo.llamadas()).isEqualTo(2);
        assertThat(filas()).isZero();
    }

    /** Una herramienta de prueba que pide confirmación. */
    static class AltaConConfirmacion {
        final List<String> ejecutadas = new ArrayList<>();

        @Tool(requiresConfirmation = true, description = "Da de alta.")
        public String darDeAlta(String nombre) {
            ejecutadas.add(nombre);
            return "Dado de alta: " + nombre;
        }
    }

    @Test
    void requiresConfirmationDetieneElBucleHastaQueAlguienDecide() {
        var herramienta = new AltaConConfirmacion();
        var modelo = new ModeloFalso(
            pide("darDeAlta", "{\"nombre\": \"Webcam\"}"),
            new AssistantMessage(RESPUESTA));

        ChatResponse pausada = ChatClient.builder(modelo).build().prompt()
            .user(PETICION).tools(herramienta).call().chatResponse();

        // El bucle se para tras la primera vuelta, sin ejecutar nada.
        assertThat(modelo.llamadas()).isEqualTo(1);
        assertThat(herramienta.ejecutadas).isEmpty();
        assertThat(ToolCallDecisions.awaitingDecision(pausada))
            .containsExactly("llamada-1");

        // Reanudar: el prompt con las herramientas y la respuesta pausada.
        var prompt = new Prompt(List.of(new UserMessage(PETICION)),
            ToolCallingChatOptions.builder()
                .toolCallbacks(ToolCallbacks.from(herramienta)).build());
        ToolCallingManager gestor = ToolCallingManager.builder().build();
        assertThatThrownBy(() -> gestor.executeToolCalls(prompt, pausada))
            .isInstanceOfSatisfying(
                ToolCallConfirmationRequiredException.class,
                e -> assertThat(e.getToolCallIds())
                    .containsExactly("llamada-1"));
        var resultado = gestor.executeToolCalls(prompt, pausada,
            ToolCallDecisions.of(ToolCallDecision.allow("llamada-1")));

        assertThat(herramienta.ejecutadas).containsExactly("Webcam");
        var vuelta = (ToolResponseMessage) resultado.conversationHistory()
            .getLast();
        assertThat(vuelta.getResponses().getFirst().responseData())
            .isEqualTo("\"Dado de alta: Webcam\"");
    }
}
