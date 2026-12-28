package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;

import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.SystemMessage;
import org.springframework.ai.chat.messages.UserMessage;

/**
 * Cambia el DNI, el teléfono y la dirección de correo de los mensajes del
 * usuario y de sistema por una marca, justo antes de la llamada al modelo:
 * lo que llega al proveedor va enmascarado. Va cerca del modelo, detrás
 * de RegistroSalidasAdvisor (LOWEST_PRECEDENCE - 1000). No toca los
 * resultados de las herramientas ni lo que responde el modelo, y no
 * reconoce nombres de personas: solo lo que casa con sus patrones.
 */
public class EnmascararDatosAdvisor implements CallAdvisor {

    /** Junto al modelo, detrás de RegistroSalidasAdvisor. */
    public static final int ORDEN = RegistroSalidasAdvisor.ORDEN + 100;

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
        List<Message> mensajes = new ArrayList<>();
        for (Message m : llamada.prompt().getInstructions()) {
            mensajes.add(enmascarado(m));
        }
        ChatClientRequest enmascarada = llamada.mutate()
            .prompt(llamada.prompt().mutate().messages(mensajes).build())
            .build();
        return cadena.nextCall(enmascarada);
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
