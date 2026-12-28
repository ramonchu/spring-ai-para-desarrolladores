package com.ejemplo.catalogo.asistente;

import java.util.List;

/**
 * La petición ha pasado un límite de spring.ai.tools.limits: el bucle de
 * herramientas se ha cortado y el texto de la respuesta es el aviso del
 * límite, no una respuesta del modelo.
 */
public class LimiteDeLlamadas extends RuntimeException {

    private final List<RespuestaPeticion.Llamada> llamadas;

    LimiteDeLlamadas(String aviso, List<RespuestaPeticion.Llamada> llamadas) {
        super(aviso);
        this.llamadas = List.copyOf(llamadas);
    }

    public List<RespuestaPeticion.Llamada> llamadas() {
        return llamadas;
    }
}
