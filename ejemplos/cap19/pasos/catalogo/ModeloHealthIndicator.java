package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.model.ChatModel;
import org.springframework.boot.health.contributor.Health;
import org.springframework.boot.health.contributor.HealthIndicator;
import org.springframework.stereotype.Component;

/**
 * La salud del modelo, con una llamada de prueba en cada comprobación: si
 * el proveedor no responde, /actuator/health da DOWN. Es el error
 * provocado 2 del capítulo 19; no se queda en catalogo.
 */
@Component
class ModeloHealthIndicator implements HealthIndicator {

    private final ChatModel modelo;

    ModeloHealthIndicator(ChatModel modelo) {
        this.modelo = modelo;
    }

    @Override
    public Health health() {
        try {
            modelo.call("Responde solo: sí.");
            return Health.up().build();
        } catch (RuntimeException e) {
            return Health.down(e).build();
        }
    }
}
