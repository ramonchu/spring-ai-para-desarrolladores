package com.ejemplo.catalogo.asistente;

import java.util.List;
import java.util.NoSuchElementException;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.mcp.annotation.McpTool;
import org.springframework.ai.mcp.annotation.McpTool.McpAnnotations;
import org.springframework.ai.mcp.annotation.McpToolParam;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * Las herramientas que el modelo puede pedir: consultan los productos de
 * catalogo y no cambian nada. Con @Tool las usa el asistente de catalogo;
 * con @McpTool, las publica el servidor MCP. Las dos anotaciones llevan
 * la misma descripción.
 */
@Component
public class HerramientasCatalogo {

    static final String CONSULTAR = "Devuelve el producto con ese"
        + " identificador, con su nombre y su precio en euros. Falla si no"
        + " existe.";
    static final String ID = "Identificador del producto";
    static final String BUSCAR_NOMBRE = "Busca los productos cuyo nombre"
        + " contiene el texto, sin distinguir mayúsculas. Devuelve una"
        + " lista, vacía si no hay ninguno.";
    static final String TEXTO = "Una palabra del nombre, como teclado";
    static final String BUSCAR = "Devuelve los productos que cuestan como"
        + " mucho ese precio en euros, del más barato al más caro.";
    static final String PRECIO_MAXIMO = "Precio máximo en euros";
    static final String LISTAR =
        "Devuelve todos los productos con su precio en euros.";

    private static final Logger log =
        LoggerFactory.getLogger(HerramientasCatalogo.class);

    private final ProductoRepository productos;

    public HerramientasCatalogo(ProductoRepository productos) {
        this.productos = productos;
    }

    @Tool(description = CONSULTAR)
    @McpTool(description = CONSULTAR,
        annotations = @McpAnnotations(readOnlyHint = true,
            openWorldHint = false))
    public Producto consultarProducto(
            @ToolParam(description = ID) @McpToolParam(description = ID)
            long id) {
        log.info("Herramienta consultarProducto, id {}", id);
        return productos.findById(id).orElseThrow(() ->
            new NoSuchElementException("No hay ningún producto con el id "
                + id));
    }

    @Tool(description = BUSCAR_NOMBRE)
    @McpTool(description = BUSCAR_NOMBRE,
        annotations = @McpAnnotations(readOnlyHint = true,
            openWorldHint = false))
    public List<Producto> buscarPorNombre(
            @ToolParam(description = TEXTO) @McpToolParam(description = TEXTO)
            String texto) {
        log.info("Herramienta buscarPorNombre, texto «{}»", texto);
        return productos.findByNombreContainingIgnoreCase(texto);
    }

    @Tool(description = BUSCAR)
    @McpTool(name = "buscarPorPrecio", description = BUSCAR,
        annotations = @McpAnnotations(readOnlyHint = true,
            openWorldHint = false))
    public List<Producto> buscarProductos(
            @ToolParam(description = PRECIO_MAXIMO)
            @McpToolParam(description = PRECIO_MAXIMO)
            double precioMaximo) {
        log.info("Herramienta buscarProductos, precioMaximo {}", precioMaximo);
        return productos.findByPrecioLessThanEqualOrderByPrecio(precioMaximo);
    }

    @Tool(description = LISTAR)
    @McpTool(description = LISTAR,
        annotations = @McpAnnotations(readOnlyHint = true,
            openWorldHint = false))
    public List<Producto> listarProductos() {
        log.info("Herramienta listarProductos");
        return productos.findAll();
    }
}
