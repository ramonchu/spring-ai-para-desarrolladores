package com.ejemplo.asistentemcp;

import java.util.List;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

/**
 * Una herramienta local con el nombre de una de catalogo. No tiene base
 * de datos: devuelve siempre una lista vacía.
 */
@Component
public class HerramientasLocales {

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasLocales.class);

    @Tool(description = "Devuelve los productos que cuestan como mucho"
        + " ese precio en euros, del más barato al más caro.")
    public List<String> buscarProductos(
            @ToolParam(description = "Precio máximo en euros")
            double precioMaximo) {
        log.info("Herramienta local buscarProductos, precioMaximo {}",
            precioMaximo);
        return List.of();
    }
}
