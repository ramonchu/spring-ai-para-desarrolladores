package com.ejemplo.catalogo.asistente;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * La herramienta que escribe, con confirmación: Spring AI no la ejecuta
 * hasta que una persona decide sobre la llamada.
 */
@Component
public class HerramientasAlta {

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasAlta.class);

    private final ProductoRepository productos;

    public HerramientasAlta(ProductoRepository productos) {
        this.productos = productos;
    }

    @Tool(requiresConfirmation = true,
        description = "Da de alta un producto en el catálogo con su"
        + " ficha y devuelve el producto creado.")
    public Producto proponerAlta(
            @ToolParam(description = "La ficha del producto, con el precio"
                + " en euros") FichaProducto ficha) {
        log.info("Herramienta proponerAlta, {}", ficha);
        return productos.save(
            new Producto(null, ficha.nombre(), ficha.precio()));
    }
}
