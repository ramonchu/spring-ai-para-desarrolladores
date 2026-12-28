package com.ejemplo.catalogo.asistente;

import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import reactor.core.publisher.Flux;

/**
 * La conversación del capítulo 11 con la respuesta por partes: cada parte
 * sale como un evento del servidor (text/event-stream) en cuanto llega del
 * proveedor. Spring MVC se suscribe al flujo y escribe cada elemento.
 */
@RestController
public class AsistenteStreamController {

    private final ConversacionService conversaciones;

    public AsistenteStreamController(ConversacionService conversaciones) {
        this.conversaciones = conversaciones;
    }

    @GetMapping(path = "/asistente/conversaciones/{id}/stream",
        produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public Flux<String> responder(@PathVariable String id,
            @RequestParam String mensaje) {
        return conversaciones.responderPorPartes(id, mensaje);
    }
}
