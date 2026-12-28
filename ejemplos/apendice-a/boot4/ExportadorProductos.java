package com.ejemplo.catalogo;

import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

@Component
public class ExportadorProductos {

    private final ProductoRepository productos;
    private final JsonMapper mapper;

    public ExportadorProductos(ProductoRepository productos,
            JsonMapper mapper) {
        this.productos = productos;
        this.mapper = mapper;
    }

    public String exportar() {
        return mapper.writeValueAsString(productos.findAll());
    }
}
