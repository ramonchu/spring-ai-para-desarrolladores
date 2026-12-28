package com.ejemplo.antiguo;

import java.util.List;

import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.session.DefaultSessionService;
import org.springframework.ai.session.InMemorySessionRepository;

/** Dos turnos contra un modelo falso: qué mensajes lleva cada petición. */
public class Comprobar {

    public static void main(String[] args) {
        ChatModel modelo = Comprobar::responder;
        var sesiones = DefaultSessionService.builder()
                .sessionRepository(InMemorySessionRepository.builder().build())
                .build();
        var asistente = new AsistenteSoporte(modelo, sesiones);
        asistente.responder("teclado", "¿Cómo se limpia el teclado?");
        asistente.responder("teclado", "¿Y la garantía?");
    }

    private static ChatResponse responder(Prompt prompt) {
        System.out.println("Petición, mensajes: "
                + prompt.getInstructions().size());
        prompt.getInstructions().forEach(m -> System.out.println(
                "  " + m.getMessageType().getValue() + ": " + m.getText()));
        return new ChatResponse(List.of(
                new Generation(new AssistantMessage("(respuesta)"))));
    }
}
