package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;

import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.ai.chat.client.advisor.api.StreamAdvisor;
import org.springframework.ai.chat.client.advisor.api.StreamAdvisorChain;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.SystemMessage;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.core.Ordered;

import reactor.core.publisher.Flux;

/**
 * Cambia el DNI, el teléfono y la dirección de correo de los mensajes del
 * usuario y de sistema por una marca, antes de que la llamada siga por la
 * cadena: el modelo, el proveedor, el registro de salidas y el registro de
 * SimpleLoggerAdvisor reciben el texto enmascarado. Va casi el primero de
 * la cadena, antes que la memoria y que ToolCallingAdvisor. No toca los
 * resultados de las herramientas ni lo que responde el modelo, y no
 * reconoce nombres de personas: solo lo que casa con sus patrones.
 * Enmascara también en la llamada por partes: una cadena por partes solo
 * lleva los advisors que son StreamAdvisor.
 */
public class EnmascararDatosAdvisor implements CallAdvisor, StreamAdvisor {

    /** Antes que la memoria (HIGHEST_PRECEDENCE + 200) y que el resto. */
    public static final int ORDEN = Ordered.HIGHEST_PRECEDENCE + 100;

    /** Ocho cifras y la letra, o un NIE: X, Y o Z, siete cifras y la letra. */
    static final Pattern DNI = Pattern.compile(
        "\\b(?:\\d{8}|[XYZ]\\d{7})[- ]?[A-HJ-NP-TV-Z]\\b");
    /**
     * Nueve cifras seguidas o en grupos de tres separados por un espacio,
     * un punto o un guion, con el prefijo +34 delante o sin él.
     */
    static final Pattern TELEFONO = Pattern.compile(
        "(?<![\\d+])(?:\\+34[ .-]?)?\\d{3}([ .-]?)\\d{3}\\1\\d{3}(?!\\d)");
    static final Pattern CORREO = Pattern.compile(
        "\\b[\\w.+-]+@[\\w-]+(?:\\.[\\w-]+)+\\b");

    @Override
    public String getName() {
        return "EnmascararDatosAdvisor";
    }

    @Override
    public int getOrder() {
        return ORDEN;
    }

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest llamada,
            CallAdvisorChain cadena) {
        return cadena.nextCall(enmascarada(llamada));
    }

    @Override
    public Flux<ChatClientResponse> adviseStream(ChatClientRequest llamada,
            StreamAdvisorChain cadena) {
        return cadena.nextStream(enmascarada(llamada));
    }

    private static ChatClientRequest enmascarada(ChatClientRequest llamada) {
        List<Message> mensajes = new ArrayList<>();
        for (Message m : llamada.prompt().getInstructions()) {
            mensajes.add(enmascarado(m));
        }
        return llamada.mutate()
            .prompt(llamada.prompt().mutate().messages(mensajes).build())
            .build();
    }

    private static Message enmascarado(Message m) {
        if (m instanceof UserMessage u) {
            return UserMessage.builder().text(enmascarar(u.getText()))
                .media(u.getMedia()).metadata(u.getMetadata()).build();
        }
        if (m instanceof SystemMessage s) {
            return SystemMessage.builder().text(enmascarar(s.getText()))
                .metadata(s.getMetadata()).build();
        }
        return m;
    }

    /** El texto con cada dato cambiado por su marca. */
    static String enmascarar(String texto) {
        if (texto == null) {
            return null;
        }
        String t = CORREO.matcher(texto).replaceAll("[CORREO]");
        t = DNI.matcher(t).replaceAll("[DNI]");
        return TELEFONO.matcher(t).replaceAll("[TELÉFONO]");
    }
}
