package com.ejemplo.catalogo;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;

@Component
public class ExportadorProductos {

    private final ProductoRepository productos;
    private final ObjectMapper mapper;

    public ExportadorProductos(ProductoRepository productos,
            ObjectMapper mapper) {
        this.productos = productos;
        this.mapper = mapper;
    }

    public String exportar() throws JsonProcessingException {
        return mapper.writeValueAsString(productos.findAll());
    }
}
