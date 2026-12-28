package com.ejemplo.catalogo.asistente;

import org.springframework.ai.tool.ToolCallbackProvider;
import org.springframework.ai.tool.method.MethodToolCallbackProvider;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Publica por MCP las @Tool de HerramientasAltaDirecta: el servidor MCP
 * publica también cada ToolCallbackProvider del contexto.
 */
@Configuration
class AltaPorMcp {

    @Bean
    ToolCallbackProvider herramientasAltaPorMcp(
            HerramientasAltaDirecta alta) {
        return MethodToolCallbackProvider.builder().toolObjects(alta).build();
    }
}
