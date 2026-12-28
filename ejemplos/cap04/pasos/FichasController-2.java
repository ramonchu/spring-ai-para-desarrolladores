package com.ejemplo.catalogo.asistente;

import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import tools.jackson.core.JacksonException;

@RestController
public class FichasController {

    private final FichasService fichas;

    public FichasController(FichasService fichas) {
        this.fichas = fichas;
    }

    @PostMapping(path = "/asistente/fichas",
        consumes = MediaType.TEXT_PLAIN_VALUE)
    public FichaProducto extraer(@RequestBody String correo) {
        return fichas.extraer(correo);
    }

    @ExceptionHandler(JacksonException.class)
    ProblemDetail noEsUnaFicha(JacksonException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_GATEWAY, e.getOriginalMessage());
        problema.setTitle("La respuesta del modelo no es una ficha");
        return problema;
    }
}
