package com.ejemplo.catalogo.asistente;

import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class FichasController {

    private final FichasService fichas;

    public FichasController(FichasService fichas) {
        this.fichas = fichas;
    }

    @PostMapping(path = "/asistente/fichas",
        consumes = MediaType.TEXT_PLAIN_VALUE)
    public String extraer(@RequestBody String correo) {
        return fichas.extraer(correo);
    }
}
