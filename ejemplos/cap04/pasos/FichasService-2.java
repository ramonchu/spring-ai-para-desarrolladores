package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

@Service
public class FichasService {

    private static final Resource EXTRAER_FICHA =
        new ClassPathResource("prompts/extraer-ficha.st");

    private final ChatClient chatClient;

    public FichasService(ChatClient.Builder builder) {
        this.chatClient = builder
            .defaultSystem(EXTRAER_FICHA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
    }

    public FichaProducto extraer(String correo) {
        return chatClient.prompt()
            .user(correo)
            .options(ChatOptions.builder().maxTokens(4000))
            .call()
            .entity(FichaProducto.class);
    }
}
