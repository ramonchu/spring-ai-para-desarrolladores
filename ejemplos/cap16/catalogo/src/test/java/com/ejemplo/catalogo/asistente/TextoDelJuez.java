package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.core.Ordered;

/**
 * El texto que devolvió el juez en su última llamada. RelevancyEvaluator
 * y FactCheckingEvaluator solo lo convierten en isPass(): pasa si es
 * «yes», sin distinguir mayúsculas, y getFeedback() queda vacío. Las
 * llamadas al juez van de una en una.
 */
class TextoDelJuez implements CallAdvisor {

    private volatile String ultimo;

    @Override
    public String getName() {
        return "TextoDelJuez";
    }

    @Override
    public int getOrder() {
        return Ordered.HIGHEST_PRECEDENCE;
    }

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest llamada,
            CallAdvisorChain cadena) {
        ultimo = null;
        ChatClientResponse respuesta = cadena.nextCall(llamada);
        if (respuesta.chatResponse() != null) {
            ultimo = respuesta.chatResponse().getResult().getOutput()
                .getText();
        }
        return respuesta;
    }

    String ultimo() {
        return ultimo;
    }
}
