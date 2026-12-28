package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.metadata.Usage;
import org.springframework.ai.chat.model.ChatResponse;

public record Descripcion(String texto, String modelo,
        String motivoParada, Integer tokensEntrada,
        Integer tokensSalida) {

    static Descripcion de(ChatResponse respuesta) {
        Usage uso = respuesta.getMetadata().getUsage();
        return new Descripcion(
            respuesta.getResult().getOutput().getText(),
            respuesta.getMetadata().getModel(),
            respuesta.getResult().getMetadata().getFinishReason(),
            uso.getPromptTokens(),
            uso.getCompletionTokens());
    }
}
