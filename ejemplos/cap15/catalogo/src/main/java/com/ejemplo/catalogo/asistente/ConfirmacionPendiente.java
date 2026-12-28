package com.ejemplo.catalogo.asistente;

import java.util.List;

/**
 * La respuesta del modelo pide llamadas que esperan la confirmación de
 * una persona (@Tool(requiresConfirmation = true)): Spring AI no las ha
 * ejecutado, y POST /asistente/peticiones no sabe pedir esa confirmación.
 */
public class ConfirmacionPendiente extends RuntimeException {

    private final List<String> esperan;
    private final List<RespuestaPeticion.Llamada> llamadas;

    ConfirmacionPendiente(List<String> esperan,
            List<RespuestaPeticion.Llamada> llamadas) {
        super("Las llamadas " + esperan + " esperan la confirmación de una"
            + " persona y no se han ejecutado");
        this.esperan = List.copyOf(esperan);
        this.llamadas = List.copyOf(llamadas);
    }

    /** Las claves de las llamadas que esperan, como las da Spring AI. */
    public List<String> esperan() {
        return esperan;
    }

    public List<RespuestaPeticion.Llamada> llamadas() {
        return llamadas;
    }
}
