package com.ejemplo.catalogo.asistente;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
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

    @GetMapping("/asistente/productos/{id}/descripcion")
    public ResponseEntity<Descripcion> describir(@PathVariable long id) {
        return asistente.describir(id)
            .map(ResponseEntity::ok)
            .orElse(ResponseEntity.notFound().build());
    }
}
