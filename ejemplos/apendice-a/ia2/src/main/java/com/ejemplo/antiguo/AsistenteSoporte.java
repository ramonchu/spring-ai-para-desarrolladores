package com.ejemplo.antiguo;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.openai.OpenAiChatOptions;
import org.springframework.ai.session.EventFilter;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.session.advisor.SessionAdvisors;

public class AsistenteSoporte {

    private final ChatClient chat;

    public AsistenteSoporte(ChatModel modelo, SessionService sesiones) {
        chat = ChatClient.builder(modelo)
                .defaultOptions(OpenAiChatOptions.builder()
                        .temperature(0.0))
                .defaultAdvisors(SessionAdvisors.builder(sesiones)
                        .memory(m -> m.eventFilter(EventFilter.lastN(20)))
                        .build())
                .build();
    }

    public String responder(String conversacion, String pregunta) {
        return chat.prompt(pregunta)
                .advisors(SessionAdvisors.session(conversacion))
                .call()
                .content();
    }
}
