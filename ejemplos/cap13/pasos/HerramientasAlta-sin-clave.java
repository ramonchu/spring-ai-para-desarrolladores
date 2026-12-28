package com.ejemplo.catalogo.asistente;

import java.util.Set;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

import jakarta.validation.ConstraintViolation;
import jakarta.validation.ConstraintViolationException;
import jakarta.validation.Validator;

/**
 * La herramienta que escribe: propone el alta y la deja pendiente.
 * Ningún producto se crea hasta que una persona la confirma.
 */
@Component
public class HerramientasAlta {

    /** La clave de ToolContext con quién pregunta. */
    static final String USUARIO = "usuario";

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasAlta.class);

    private final AltasPendientes altas;
    private final Validator validator;

    public HerramientasAlta(AltasPendientes altas, Validator validator) {
        this.altas = altas;
        this.validator = validator;
    }

    @Tool(description = "Propone dar de alta un producto en el catálogo con"
        + " su ficha. No lo crea: deja un alta pendiente que una persona"
        + " confirma o rechaza, y devuelve su identificador y su estado.")
    public AltaPendiente proponerAlta(
            @ToolParam(description = "La ficha del producto, con el precio"
                + " en euros") FichaProducto ficha,
            ToolContext contexto) {
        log.info("Herramienta proponerAlta, {}", ficha);
        Set<ConstraintViolation<FichaProducto>> errores =
            validator.validate(ficha);
        if (!errores.isEmpty()) {
            throw new ConstraintViolationException(errores);
        }
        if (ficha.precio() == null) {
            throw new IllegalArgumentException(
                "La ficha no tiene precio: sin precio no se propone el alta");
        }
        String usuario = (String) contexto.getContext().get(USUARIO);
        return altas.guardar(UUID.randomUUID(), ficha, usuario);
    }
}
