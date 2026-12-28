package com.ejemplo.catalogo.asistente;

import org.springframework.ai.session.InMemorySessionRepository;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Las sesiones, en la memoria de la aplicación: con este repositorio,
 * el starter no crea el suyo en PostgreSQL.
 */
@Configuration
class SesionesEnMemoria {

    @Bean
    InMemorySessionRepository sesiones() {
        return InMemorySessionRepository.builder().build();
    }
}
