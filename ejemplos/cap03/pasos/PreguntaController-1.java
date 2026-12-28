package com.ejemplo.catalogo.asistente;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class PreguntaController {

    private final AsistenteService asistente;

    public PreguntaController(AsistenteService asistente) {
        this.asistente = asistente;
    }

    @GetMapping("/asistente/pregunta")
    public String preguntar(@RequestParam String texto) {
        return asistente.preguntar(texto);
    }
}
