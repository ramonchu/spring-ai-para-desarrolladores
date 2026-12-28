package com.ejemplo.catalogo.asistente;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class DocumentosController {

    private final DocumentosService documentos;

    public DocumentosController(DocumentosService documentos) {
        this.documentos = documentos;
    }

    @GetMapping("/asistente/documentos")
    public String responder(@RequestParam String pregunta,
            @RequestParam(required = false) Integer producto) {
        return documentos.responder(pregunta, producto);
    }
}
