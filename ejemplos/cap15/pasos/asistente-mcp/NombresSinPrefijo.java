package com.ejemplo.asistentemcp;

import org.springframework.ai.mcp.modern.client.McpModernToolNamePrefixGenerator;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Las herramientas de catalogo, con su nombre, sin «catalogo_» delante. */
@Configuration
class NombresSinPrefijo {

    @Bean
    McpModernToolNamePrefixGenerator sinPrefijo() {
        return McpModernToolNamePrefixGenerator.noPrefix();
    }
}
