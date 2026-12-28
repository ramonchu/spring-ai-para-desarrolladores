package com.ejemplo.catalogo.asistente;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.ResponseEntity;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.metadata.Usage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

@Service
public class FichasService {

    private static final Logger log =
        LoggerFactory.getLogger(FichasService.class);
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
        ResponseEntity<ChatResponse, FichaProducto> respuesta =
            chatClient.prompt()
                .user(correo)
                .options(ChatOptions.builder().maxTokens(4000))
                .call()
                .responseEntity(FichaProducto.class,
                    spec -> spec.useProviderStructuredOutput());
        anotarUso(respuesta.response());
        return respuesta.entity();
    }

    private static void anotarUso(ChatResponse respuesta) {
        Usage uso = respuesta.getMetadata().getUsage();
        log.info("Extracción: {} tokens de entrada y {} de salida;"
                + " motivo de parada {}",
            uso.getPromptTokens(), uso.getCompletionTokens(),
            respuesta.getResult().getMetadata().getFinishReason());
    }
}
