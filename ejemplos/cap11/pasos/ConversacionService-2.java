package com.ejemplo.catalogo.asistente;

import java.util.List;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.session.advisor.SessionAdvisors;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Responde a cada mensaje de una conversación con los mensajes
 * anteriores de esa conversación, que guarda la sesión.
 */
@Service
public class ConversacionService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");

    private final ChatClient chatClient;

    public ConversacionService(ChatClient.Builder builder,
            SessionService sesiones) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .defaultAdvisors(SessionAdvisors.builder(sesiones).build())
            .build();
    }

    public Respuesta responder(String conversacion, String mensaje) {
        String texto = chatClient.prompt()
            .user(mensaje)
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(SessionAdvisors.session(conversacion))
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "conversacion"))
            .call()
            .content();
        return new Respuesta(texto, List.of());
    }
}
