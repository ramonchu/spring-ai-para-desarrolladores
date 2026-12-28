package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.model.ChatModel;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class PreguntaController {

    private final ChatModel chatModel;

    public PreguntaController(ChatModel chatModel) {
        this.chatModel = chatModel;
    }

    @GetMapping("/asistente/pregunta")
    public String preguntar(@RequestParam String texto) {
        return chatModel.call(texto);
    }
}
