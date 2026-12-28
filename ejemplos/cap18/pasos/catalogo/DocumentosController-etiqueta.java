package com.ejemplo.catalogo.asistente;

import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import io.micrometer.core.instrument.Metrics;
import tools.jackson.core.JacksonException;

@RestController
public class DocumentosController {

    private final DocumentosService documentos;

    public DocumentosController(DocumentosService documentos) {
        this.documentos = documentos;
    }

    @GetMapping("/asistente/documentos")
    public Respuesta responder(@RequestParam String pregunta,
            @RequestParam(required = false) Integer producto) {
        // Cuántas veces se hace cada pregunta: un contador por pregunta.
        Metrics.counter("asistente.preguntas", "pregunta", pregunta)
            .increment();
        return documentos.responder(pregunta, producto);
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
