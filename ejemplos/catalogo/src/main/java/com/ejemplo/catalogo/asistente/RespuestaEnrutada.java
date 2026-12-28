package com.ejemplo.catalogo.asistente;

import java.util.List;

/**
 * La respuesta a una petición enrutada: una parte por tarea, con lo que
 * devolvió su camino, y lo que ha costado la petición entera.
 */
public record RespuestaEnrutada(List<Parte> partes, Cuenta.Coste coste) {

    public RespuestaEnrutada {
        partes = List.copyOf(partes);
    }

    /**
     * Una tarea: su categoría, su texto y el resultado de su camino (un
     * AltaEncadenada.Resultado, una RespuestaPeticion, una Respuesta con
     * citas o el texto de la que no se atiende).
     */
    public record Parte(EnrutadorPeticiones.Categoria categoria, String texto,
            Object resultado) {
    }
}
