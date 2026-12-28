package com.ejemplo.catalogo.asistente;

import java.util.Set;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.ResponseEntity;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.client.advisor.StructuredOutputValidationAdvisor;
import org.springframework.ai.chat.metadata.Usage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

import jakarta.validation.ConstraintViolation;
import jakarta.validation.ConstraintViolationException;
import jakarta.validation.Validator;

@Service
public class FichasService {

    private static final Logger log =
        LoggerFactory.getLogger(FichasService.class);
    private static final Resource EXTRAER_FICHA =
        new ClassPathResource("prompts/extraer-ficha.st");

    private final ChatClient chatClient;
    private final Validator validator;

    public FichasService(ChatClient.Builder builder, Validator validator) {
        this.chatClient = builder
            .defaultSystem(EXTRAER_FICHA)
            .defaultAdvisors(
                new SimpleLoggerAdvisor(),
                StructuredOutputValidationAdvisor.builder()
                    .outputType(FichaProducto.class)
                    .maxRepeatAttempts(2)
                    .build())
            .build();
        this.validator = validator;
    }

    public FichaProducto extraer(String correo) {
        ResponseEntity<ChatResponse, FichaProducto> respuesta =
            chatClient.prompt()
                .user(correo)
                .options(ChatOptions.builder().maxTokens(4000))
                .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                    "ficha"))
                .call()
                .responseEntity(FichaProducto.class);
        anotarUso(respuesta.response());
        FichaProducto ficha = respuesta.entity();
        Set<ConstraintViolation<FichaProducto>> errores =
            validator.validate(ficha);
        if (!errores.isEmpty()) {
            throw new ConstraintViolationException(errores);
        }
        return ficha;
    }

    private static void anotarUso(ChatResponse respuesta) {
        Usage uso = respuesta.getMetadata().getUsage();
        log.info("Extracción: {} tokens de entrada y {} de salida;"
                + " motivo de parada {}",
            uso.getPromptTokens(), uso.getCompletionTokens(),
            respuesta.getResult().getMetadata().getFinishReason());
    }
}
