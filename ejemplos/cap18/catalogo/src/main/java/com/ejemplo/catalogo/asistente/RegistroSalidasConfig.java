package com.ejemplo.catalogo.asistente;

import java.nio.file.Path;
import java.time.Clock;

import org.springframework.ai.chat.client.ChatClientBuilderCustomizer;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
class RegistroSalidasConfig {

    @Bean
    RegistroSalidasAdvisor registroSalidas(
            @Value("${asistente.registro-salidas.carpeta}") String carpeta,
            @Value("${spring.ai.openai.base-url}") String direccionBase) {
        var lista = new ListaModelos(direccionBase);
        return new RegistroSalidasAdvisor(Path.of(carpeta), lista::fechado,
            Clock.systemDefaultZone());
    }

    @Bean
    ChatClientBuilderCustomizer conRegistroSalidas(
            RegistroSalidasAdvisor registro) {
        return builder -> builder.defaultAdvisors(registro);
    }

    /** El DNI, el teléfono y el correo, enmascarados en cada ChatClient. */
    @Bean
    ChatClientBuilderCustomizer conDatosEnmascarados() {
        return builder -> builder.defaultAdvisors(new EnmascararDatosAdvisor());
    }
}
