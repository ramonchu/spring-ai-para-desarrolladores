package com.ejemplo.catalogo.asistente;

import java.time.Instant;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.session.SessionService;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;

/**
 * Borra las conversaciones caducadas con sus eventos. Spring AI no lo
 * hace por su cuenta: una sesión caducada se sigue leyendo hasta que
 * alguien llama a deleteExpiredSessions. Solo en el servidor web: con
 * el perfil ingesta, la tarea programada no dejaría terminar la
 * aplicación.
 */
@Configuration
@ConditionalOnWebApplication
@EnableScheduling
class ConversacionesCaducadas {

    private static final Logger log =
        LoggerFactory.getLogger(ConversacionesCaducadas.class);

    private final SessionService sesiones;

    ConversacionesCaducadas(SessionService sesiones) {
        this.sesiones = sesiones;
    }

    @Scheduled(fixedDelayString = "${asistente.conversaciones.limpieza}",
        initialDelayString = "${asistente.conversaciones.limpieza}")
    void borrar() {
        int borradas = sesiones.deleteExpiredSessions(Instant.now());
        if (borradas > 0) {
            log.info("Conversaciones caducadas borradas: {}", borradas);
        }
    }
}
