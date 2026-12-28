package com.ejemplo.catalogo.asistente;

import java.util.NoSuchElementException;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;

/** Una persona confirma o rechaza un alta pendiente. */
@RestController
public class ConfirmacionController {

    /** El cuerpo: {"decision": "confirmar"} o {"decision": "rechazar"}. */
    public record Decision(@NotNull Valor decision) {
        public enum Valor { confirmar, rechazar }
    }

    private final AltasPendientes altas;

    public ConfirmacionController(AltasPendientes altas) {
        this.altas = altas;
    }

    @PostMapping("/asistente/confirmaciones/{id}")
    public AltaPendiente decidir(@PathVariable UUID id,
            @Valid @RequestBody Decision decision) {
        return switch (decision.decision()) {
            case confirmar -> altas.confirmar(id);
            case rechazar -> altas.rechazar(id);
        };
    }

    @ExceptionHandler(NoSuchElementException.class)
    ProblemDetail noExiste(NoSuchElementException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.NOT_FOUND, e.getMessage());
        problema.setTitle("El alta pendiente no existe");
        return problema;
    }

    @ExceptionHandler(IllegalStateException.class)
    ProblemDetail yaResuelta(IllegalStateException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.CONFLICT, e.getMessage());
        problema.setTitle("El alta ya no está pendiente");
        return problema;
    }
}
