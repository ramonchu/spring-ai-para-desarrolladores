package com.ejemplo.antiguo;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.MessageChatMemoryAdvisor;
import org.springframework.ai.chat.client.advisor.PromptChatMemoryAdvisor;
import org.springframework.ai.chat.client.advisor.ToolCallAdvisor;
import org.springframework.ai.chat.memory.ChatMemory;
import org.springframework.ai.chat.memory.MessageWindowChatMemory;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.openai.OpenAiChatOptions;

public class AsistenteSoporte {

    private final ChatClient conMemoria;
    private final ChatClient conResumen;

    public AsistenteSoporte(ChatModel modelo) {
        ChatMemory memoria = MessageWindowChatMemory.builder()
                .maxMessages(20)
                .build();
        conMemoria = ChatClient.builder(modelo)
                .defaultOptions(OpenAiChatOptions.builder()
                        .temperature(0.0)
                        .build())
                .defaultAdvisors(
                        MessageChatMemoryAdvisor.builder(memoria)
                                .conversationId("soporte")
                                .build(),
                        ToolCallAdvisor.builder().build())
                .build();
        conResumen = ChatClient.builder(modelo)
                .defaultAdvisors(
                        PromptChatMemoryAdvisor.builder(memoria).build())
                .build();
    }

    public String responder(String pregunta) {
        return conMemoria.prompt(pregunta).call().content();
    }

    public String resumir(String pregunta) {
        return conResumen.prompt(pregunta).call().content();
    }
}
