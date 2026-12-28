package com.ejemplo.catalogo.asistente;

import java.util.List;

/** La respuesta a una pregunta, con las citas de lo que ha usado. */
public record Respuesta(String texto, List<Cita> citas) {

    public Respuesta {
        citas = citas == null ? List.of() : List.copyOf(citas);
    }
}
