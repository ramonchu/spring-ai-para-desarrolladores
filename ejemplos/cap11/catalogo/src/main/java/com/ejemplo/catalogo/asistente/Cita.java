package com.ejemplo.catalogo.asistente;

import org.springframework.ai.document.Document;

/** De qué documento y sección sale un dato de la respuesta. */
public record Cita(String fuente, String seccion) {

    /** La cita de un fragmento, con sus metadatos. */
    static Cita de(Document fragmento) {
        return new Cita((String) fragmento.getMetadata().get("fuente"),
            (String) fragmento.getMetadata().get("seccion"));
    }
}
