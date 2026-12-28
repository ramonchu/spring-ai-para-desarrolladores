package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClientBuilderCustomizer;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Lo que llevan todos los ChatClient de catalogo: la cuenta y el semáforo. */
@Configuration
class PatronesConfig {

    /** Uno para toda la aplicación: el límite del proveedor es de la cuenta. */
    @Bean
    LimitePorMinuto limitePorMinuto(
            @Value("${asistente.modelo.peticiones-por-minuto}") int porMinuto) {
        return new LimitePorMinuto(porMinuto);
    }

    @Bean
    ChatClientBuilderCustomizer conCuentaYSemaforo(LimitePorMinuto limite) {
        return builder -> builder.defaultAdvisors(new CuentaAdvisor(), limite);
    }
}
