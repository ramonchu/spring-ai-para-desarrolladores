package com.ejemplo.catalogo.asistente;

import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.function.Function;

import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.metadata.ChatGenerationMetadata;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.model.tool.ToolCallingChatOptions;

import reactor.core.publisher.Flux;

class ModeloFalso implements ChatModel {

    private final Function<Prompt, AssistantMessage> respuestas;
    private final List<Prompt> prompts = new ArrayList<>();
    private Duration pausa = Duration.ZERO;

    ModeloFalso(String respuesta) {
        this(prompt -> respuesta);
    }

    /** La respuesta de cada llamada, según el prompt que recibe. */
    ModeloFalso(Function<Prompt, String> respuestas) {
        this.respuestas = prompt -> new AssistantMessage(
            respuestas.apply(prompt));
    }

    /**
     * Un mensaje por llamada, en orden, y el último para las que sigan:
     * con ToolCall, una petición de llamada a una herramienta.
     */
    ModeloFalso(AssistantMessage... mensajes) {
        this.respuestas = prompt -> mensajes[
            Math.min(prompts.size(), mensajes.length) - 1];
    }

    /** Con herramientas: sin estas opciones, el cliente no las manda. */
    @Override
    public ChatOptions getOptions() {
        return ToolCallingChatOptions.builder().build();
    }

    @Override
    public ChatResponse call(Prompt prompt) {
        prompts.add(prompt);
        AssistantMessage mensaje = respuestas.apply(prompt);
        var generacion = new Generation(mensaje,
            ChatGenerationMetadata.builder()
                .finishReason(mensaje.hasToolCalls() ? "TOOL_CALLS" : "STOP")
                .build());
        return new ChatResponse(List.of(generacion),
            ChatResponseMetadata.builder().model("modelo-falso").build());
    }

    /** Por partes, una parte cada pausa, como un proveedor que las genera. */
    ModeloFalso conPausaEntrePartes(Duration pausa) {
        this.pausa = pausa;
        return this;
    }

    /**
     * Por partes: la respuesta que daría call(), troceada en palabras, cada
     * una con el espacio que la sigue; la última lleva el motivo de parada.
     */
    @Override
    public Flux<ChatResponse> stream(Prompt prompt) {
        prompts.add(prompt);
        String[] palabras = respuestas.apply(prompt).getText().split("(?<= )");
        List<ChatResponse> partes = new ArrayList<>();
        for (int i = 0; i < palabras.length; i++) {
            var generacion = new Generation(new AssistantMessage(palabras[i]),
                ChatGenerationMetadata.builder()
                    .finishReason(i == palabras.length - 1 ? "STOP" : null)
                    .build());
            partes.add(new ChatResponse(List.of(generacion),
                ChatResponseMetadata.builder().model("modelo-falso").build()));
        }
        Flux<ChatResponse> flujo = Flux.fromIterable(partes);
        return pausa.isZero() ? flujo : flujo.delayElements(pausa);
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
