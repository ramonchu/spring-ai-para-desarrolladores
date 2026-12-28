package com.ejemplo.catalogo.asistente;

import java.util.List;

import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.metadata.ChatGenerationMetadata;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.Prompt;

class ModeloFalso implements ChatModel {

    private final String respuesta;
    private Prompt ultimoPrompt;
    private int llamadas;

    ModeloFalso(String respuesta) {
        this.respuesta = respuesta;
    }

    @Override
    public ChatResponse call(Prompt prompt) {
        this.ultimoPrompt = prompt;
        this.llamadas++;
        var generacion = new Generation(new AssistantMessage(respuesta),
            ChatGenerationMetadata.builder().finishReason("STOP").build());
        return new ChatResponse(List.of(generacion),
            ChatResponseMetadata.builder().model("modelo-falso").build());
    }

    Prompt ultimoPrompt() {
        return ultimoPrompt;
    }

    int llamadas() {
        return llamadas;
    }
}
