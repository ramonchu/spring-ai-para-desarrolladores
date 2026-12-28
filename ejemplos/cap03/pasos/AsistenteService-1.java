package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.stereotype.Service;

@Service
public class AsistenteService {

    private final ChatClient chatClient;

    public AsistenteService(ChatClient.Builder builder) {
        this.chatClient = builder
            .defaultSystem("""
                Atiendes dudas sobre los productos de catalogo, \
                una tienda de periféricos. Respondes en español \
                y en pocas frases.""")
            .build();
    }

    public String preguntar(String texto) {
        return chatClient.prompt()
            .user(texto)
            .call()
            .content();
    }
}
