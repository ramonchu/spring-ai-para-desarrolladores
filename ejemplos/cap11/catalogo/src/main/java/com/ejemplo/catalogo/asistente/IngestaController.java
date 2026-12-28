package com.ejemplo.catalogo.asistente;

import java.io.IOException;

import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class IngestaController {

    private final Ingesta ingesta;

    public IngestaController(Ingesta ingesta) {
        this.ingesta = ingesta;
    }

    @PostMapping("/asistente/ingesta")
    public Ingesta.Resultado ingerir() throws IOException {
        return ingesta.ingerir();
    }
}
