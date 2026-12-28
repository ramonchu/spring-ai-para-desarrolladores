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

    /** Una llamada a una herramienta: su nombre y sus argumentos. */
    public record Llamada(String herramienta, JsonNode argumentos) {

        /** Los argumentos llegan como texto JSON; si no lo son, tal cual. */
        static Llamada de(ToolCall pedida) {
            JsonMapper json = JsonMapper.shared();
            JsonNode argumentos;
            try {
                argumentos = json.readTree(pedida.arguments());
            } catch (JacksonException e) {
                argumentos = json.getNodeFactory()
                    .stringNode(pedida.arguments());
            }
            return new Llamada(pedida.name(), argumentos);
        }
    }
}
