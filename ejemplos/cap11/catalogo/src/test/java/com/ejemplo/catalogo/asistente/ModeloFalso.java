package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;
import java.util.function.Function;

import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.metadata.ChatGenerationMetadata;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.Prompt;

class ModeloFalso implements ChatModel {

    private final Function<Prompt, String> respuestas;
    private final List<Prompt> prompts = new ArrayList<>();

    ModeloFalso(String respuesta) {
        this(prompt -> respuesta);
    }

    /** La respuesta de cada llamada, según el prompt que recibe. */
    ModeloFalso(Function<Prompt, String> respuestas) {
        this.respuestas = respuestas;
    }

    @Override
    public ChatResponse call(Prompt prompt) {
        prompts.add(prompt);
        var generacion = new Generation(
            new AssistantMessage(respuestas.apply(prompt)),
            ChatGenerationMetadata.builder().finishReason("STOP").build());
        return new ChatResponse(List.of(generacion),
            ChatResponseMetadata.builder().model("modelo-falso").build());
    }

    Prompt ultimoPrompt() {
        return prompts.getLast();
    }

    int llamadas() {
        return prompts.size();
    }

    List<Prompt> prompts() {
        return List.copyOf(prompts);
    }
}
