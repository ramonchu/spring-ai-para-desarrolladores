package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClientBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Lo que llevan todos los ChatClient de catalogo: la cuenta. */
@Configuration
class PatronesConfig {

    @Bean
    ChatClientBuilderCustomizer conCuenta() {
        return builder -> builder.defaultAdvisors(new CuentaAdvisor());
    }
}
