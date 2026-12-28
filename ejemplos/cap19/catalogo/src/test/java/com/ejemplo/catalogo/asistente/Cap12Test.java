package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Arrays;
import java.util.List;

import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.AssistantMessage.ToolCall;
import org.springframework.ai.chat.messages.ToolResponseMessage;
import org.springframework.ai.chat.messages.ToolResponseMessage.ToolResponse;
import org.springframework.ai.model.tool.ToolCallingChatOptions;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap12Test {

    static final String RESPUESTA = "Respuesta fija de ModeloFalso.";
    static final String USUARIO = "lucia.ferrer";

    @Autowired
    HerramientasCatalogo herramientas;

    @Autowired
    HerramientasAlta altas;

    /** Una respuesta del modelo que pide una llamada a una herramienta. */
    static AssistantMessage pide(String herramienta, String argumentos) {
        return AssistantMessage.builder()
            .toolCalls(List.of(new ToolCall("llamada-1", "function",
                herramienta, argumentos)))
            .build();
    }

    /** Lo que vuelve al modelo en la segunda vuelta: el resultado. */
    static ToolResponse resultado(ModeloFalso modelo) {
        var mensaje = (ToolResponseMessage) modelo.ultimoPrompt()
            .getInstructions().getLast();
        assertThat(mensaje.getResponses()).hasSize(1);
        return mensaje.getResponses().getFirst();
    }

    static JsonNode json(String texto) {
        return JsonMapper.shared().readTree(texto);
    }

    @Test
    void laHerramientaSeEjecutaYSuResultadoVuelveAlModelo() {
        var modelo = new ModeloFalso(pide("consultarProducto", "{\"id\": 1}"),
            new AssistantMessage(RESPUESTA));
        var peticiones = new PeticionesService(ChatClient.builder(modelo),
            herramientas, altas);

        RespuestaPeticion respuesta =
            peticiones.responder("¿Cuánto cuesta el producto 1?", USUARIO);

        assertThat(modelo.llamadas()).isEqualTo(2);
        var opciones = (ToolCallingChatOptions) modelo.prompts().getFirst()
            .getOptions();
        assertThat(opciones.getToolCallbacks())
            .extracting(c -> c.getToolDefinition().name())
            .containsExactlyInAnyOrder("consultarProducto", "buscarPorNombre",
                "buscarProductos", "listarProductos", "proponerAlta");
        ToolResponse vuelta = resultado(modelo);
        assertThat(vuelta.name()).isEqualTo("consultarProducto");
        assertThat(json(vuelta.responseData()).get("precio").asDouble())
            .isEqualTo(89.9);
        assertThat(respuesta.texto()).isEqualTo(RESPUESTA);
        assertThat(respuesta.llamadas()).singleElement().satisfies(l -> {
            assertThat(l.herramienta()).isEqualTo("consultarProducto");
            assertThat(l.argumentos().get("id").asLong()).isEqualTo(1);
        });
    }

    @Test
    void unFalloDeLaHerramientaVuelveAlModeloComoMensaje() {
        var modelo = new ModeloFalso(pide("consultarProducto", "{\"id\": 42}"),
            new AssistantMessage(RESPUESTA));
        var peticiones = new PeticionesService(ChatClient.builder(modelo),
            herramientas, altas);

        RespuestaPeticion respuesta =
            peticiones.responder("¿Cuánto cuesta el producto 42?", USUARIO);

        assertThat(modelo.llamadas()).isEqualTo(2);
        assertThat(resultado(modelo).responseData())
            .isEqualTo("No hay ningún producto con el id 42");
        assertThat(respuesta.texto()).isEqualTo(RESPUESTA);
    }

    @Test
    void elEsquemaDeLosParametrosSaleDeLosMetodos() {
        List<ToolCallback> definidas =
            Arrays.asList(ToolCallbacks.from(herramientas));

        assertThat(definidas).hasSize(4);
        JsonNode consultar = esquema(definidas, "consultarProducto");
        assertThat(consultar.get("properties").get("id").get("type")
            .asString()).isEqualTo("integer");
        assertThat(consultar.get("required").toString()).contains("\"id\"");
        JsonNode buscar = esquema(definidas, "buscarProductos");
        assertThat(buscar.get("properties").get("precioMaximo").get("type")
            .asString()).isEqualTo("number");
        assertThat(esquema(definidas, "listarProductos").get("properties")
            .isEmpty()).isTrue();
    }

    static JsonNode esquema(List<ToolCallback> definidas, String nombre) {
        return definidas.stream()
            .map(ToolCallback::getToolDefinition)
            .filter(d -> d.name().equals(nombre))
            .map(d -> json(d.inputSchema()))
            .findFirst().orElseThrow();
    }
}
