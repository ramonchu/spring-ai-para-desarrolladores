package com.ejemplo.catalogo.asistente;

import java.util.List;

import org.springframework.ai.chat.messages.AssistantMessage.ToolCall;

import tools.jackson.core.JacksonException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** La respuesta a una petición, con las llamadas a herramientas que pidió. */
public record RespuestaPeticion(String texto, List<Llamada> llamadas) {

    public RespuestaPeticion {
        llamadas = List.copyOf(llamadas);
    }

    /**
     * Una llamada a una herramienta: su nombre, sus argumentos y lo que
     * devolvió al modelo, o null si no le llegó nada.
     */
    public record Llamada(String herramienta, JsonNode argumentos,
            JsonNode resultado) {

        static Llamada de(ToolCall pedida) {
            return new Llamada(pedida.name(), json(pedida.arguments()), null);
        }

        Llamada con(String resultado) {
            return new Llamada(herramienta, argumentos, json(resultado));
        }

        /** Llegan como texto JSON; si no lo son, tal cual. */
        private static JsonNode json(String texto) {
            JsonMapper json = JsonMapper.shared();
            try {
                return json.readTree(texto);
            } catch (JacksonException e) {
                return json.getNodeFactory().stringNode(texto);
            }
        }
    }
}
