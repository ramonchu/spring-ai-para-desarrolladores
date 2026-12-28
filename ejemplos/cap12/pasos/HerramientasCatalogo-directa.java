package com.ejemplo.catalogo.asistente;

import java.util.List;
import java.util.NoSuchElementException;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * Las herramientas que el modelo puede pedir: consultan los productos de
 * catalogo y no cambian nada.
 */
@Component
public class HerramientasCatalogo {

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasCatalogo.class);

    private final ProductoRepository productos;

    public HerramientasCatalogo(ProductoRepository productos) {
        this.productos = productos;
    }

    @Tool(description = "Devuelve el producto con ese identificador, con"
        + " su nombre y su precio en euros. Falla si no existe.")
    public Producto consultarProducto(
            @ToolParam(description = "Identificador del producto") long id) {
        log.info("Herramienta consultarProducto, id {}", id);
        return productos.findById(id).orElseThrow(() ->
            new NoSuchElementException("No hay ningún producto con el id "
                + id));
    }

    @Tool(description = "Busca los productos cuyo nombre contiene el"
        + " texto, sin distinguir mayúsculas. Devuelve una lista, vacía si"
        + " no hay ninguno.", returnDirect = true)
    public List<Producto> buscarPorNombre(
            @ToolParam(description = "Una palabra del nombre, como teclado")
            String texto) {
        log.info("Herramienta buscarPorNombre, texto «{}»", texto);
        return productos.findByNombreContainingIgnoreCase(texto);
    }

    @Tool(description = "Devuelve los productos que cuestan como mucho"
        + " ese precio en euros, del más barato al más caro.")
    public List<Producto> buscarProductos(
            @ToolParam(description = "Precio máximo en euros")
            double precioMaximo) {
        log.info("Herramienta buscarProductos, precioMaximo {}", precioMaximo);
        return productos.findByPrecioLessThanEqualOrderByPrecio(precioMaximo);
    }

    @Tool(description = "Devuelve todos los productos con su precio en euros.")
    public List<Producto> listarProductos() {
        log.info("Herramienta listarProductos");
        return productos.findAll();
    }
}
