package com.ejemplo.catalogo.asistente;

import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

/**
 * La herramienta que escribe: propone el alta y la deja pendiente.
 * Ningún producto se crea hasta que una persona la confirma.
 */
@Component
public class HerramientasAlta {

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasAlta.class);

    private final AltasPendientes altas;

    public HerramientasAlta(AltasPendientes altas) {
        this.altas = altas;
    }

    @Tool(description = "Propone dar de alta un producto en el catálogo con"
        + " su ficha. No lo crea: deja un alta pendiente que una persona"
        + " confirma o rechaza, y devuelve su identificador y su estado.")
    public AltaPendiente proponerAlta(
            @ToolParam(description = "La ficha del producto, con el precio"
                + " en euros") FichaProducto ficha) {
        log.info("Herramienta proponerAlta, {}", ficha);
        return altas.guardar(UUID.randomUUID(), ficha, null);
    }
}
