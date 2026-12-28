package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;

import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.ai.chat.messages.AssistantMessage.ToolCall;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.core.Ordered;

/**
 * Apunta las llamadas a herramientas que pide el modelo. Va dentro de
 * ToolCallingAdvisor (HIGHEST_PRECEDENCE + 300) y ve cada vuelta del
 * bucle de herramientas. Uno por petición: guarda las de esa petición.
 */
class LlamadasAdvisor implements CallAdvisor {

    static final int ORDEN = Ordered.HIGHEST_PRECEDENCE + 400;

    private final List<RespuestaPeticion.Llamada> pedidas = new ArrayList<>();

    @Override
    public String getName() {
        return "LlamadasAdvisor";
    }

    @Override
    public int getOrder() {
        return ORDEN;
    }

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest llamada,
            CallAdvisorChain cadena) {
        ChatClientResponse respuesta = cadena.nextCall(llamada);
        ChatResponse vuelta = respuesta.chatResponse();
        if (vuelta != null) {
            for (Generation generacion : vuelta.getResults()) {
                for (ToolCall pedida : generacion.getOutput().getToolCalls()) {
                    pedidas.add(RespuestaPeticion.Llamada.de(pedida));
                }
            }
        }
        return respuesta;
    }

    List<RespuestaPeticion.Llamada> pedidas() {
        return List.copyOf(pedidas);
    }
}
