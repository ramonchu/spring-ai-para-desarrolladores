package com.ejemplo.catalogo.asistente;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * Un alta sin tabla de altas pendientes, con requiresConfirmation, como la
 * del 13: dentro de catalogo, Spring AI no la ejecuta hasta que una
 * persona decide sobre la llamada.
 */
@Component
public class HerramientasAltaDirecta {

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasAltaDirecta.class);

    private final ProductoRepository productos;

    public HerramientasAltaDirecta(ProductoRepository productos) {
        this.productos = productos;
    }

    @Tool(requiresConfirmation = true,
        description = "Crea un producto en el catálogo con su"
        + " ficha y devuelve el producto creado.")
    public Producto crearProducto(
            @ToolParam(description = "La ficha del producto, con el precio"
                + " en euros") FichaProducto ficha) {
        log.info("Herramienta crearProducto, {}", ficha);
        return productos.save(
            new Producto(null, ficha.nombre(), ficha.precio()));
    }
}
