package com.ejemplo.catalogo.asistente;

import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import tools.jackson.core.JacksonException;

@RestController
public class ConversacionController {

    private final ConversacionService conversaciones;

    public ConversacionController(ConversacionService conversaciones) {
        this.conversaciones = conversaciones;
    }

    @PostMapping(path = "/asistente/conversaciones/{id}/mensajes",
        consumes = MediaType.TEXT_PLAIN_VALUE)
    public Respuesta responder(@PathVariable String id,
            @RequestBody String mensaje) {
        return conversaciones.responder(id, mensaje);
    }

    @ExceptionHandler(CitaNoRecuperada.class)
    ProblemDetail citaNoRecuperada(CitaNoRecuperada e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_GATEWAY, e.getMessage());
        problema.setTitle("La respuesta cita un fragmento no recuperado");
        problema.setProperty("cita", e.cita());
        return problema;
    }

    @ExceptionHandler(JacksonException.class)
    ProblemDetail noEsUnaRespuesta(JacksonException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_GATEWAY, e.getOriginalMessage());
        problema.setTitle("El modelo no ha respondido con texto y citas");
        return problema;
    }
}
