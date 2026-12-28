package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.core.Ordered;

/**
 * Apunta cada llamada al modelo en la Cuenta del hilo, si la hay. Va al
 * final de la cadena, dentro de ToolCallingAdvisor: tras él solo
 * vienen LimitePorMinuto y la llamada al modelo. Ve cada vuelta del
 * bucle y cada repetición de StructuredOutputValidationAdvisor.
 */
class CuentaAdvisor implements CallAdvisor {

    static final int ORDEN = Ordered.LOWEST_PRECEDENCE - 900;

    @Override
    public String getName() {
        return "CuentaAdvisor";
    }

    @Override
    public int getOrder() {
        return ORDEN;
    }

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest llamada,
            CallAdvisorChain cadena) {
        ChatClientResponse respuesta = cadena.nextCall(llamada);
        if (Cuenta.ACTUAL.isBound()) {
            Cuenta.ACTUAL.get().anotar(respuesta.chatResponse());
        }
        return respuesta;
    }
}
