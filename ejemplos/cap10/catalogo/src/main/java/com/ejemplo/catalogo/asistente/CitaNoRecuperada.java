package com.ejemplo.catalogo.asistente;

/** La respuesta cita un fragmento que la recuperación no trajo. */
public class CitaNoRecuperada extends RuntimeException {

    private final Cita cita;

    CitaNoRecuperada(Cita cita) {
        super("La respuesta cita " + cita.fuente() + " · " + cita.seccion()
            + ", que no está entre los fragmentos recuperados");
        this.cita = cita;
    }

    public Cita cita() {
        return cita;
    }
}
