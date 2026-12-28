package com.ejemplo.catalogo;

import java.util.List;
import java.util.Map;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ProductoController {

    private final ProductoRepository productos;

    public ProductoController(ProductoRepository productos) {
        this.productos = productos;
    }

    @GetMapping("/productos")
    public List<Producto> listar() {
        return productos.findAll();
    }

    @GetMapping("/productos/{id}")
    public ResponseEntity<Producto> porId(@PathVariable long id) {
        return productos.findById(id)
            .map(ResponseEntity::ok)
            .orElse(ResponseEntity.notFound().build());
    }

    @PostMapping("/productos")
    @ResponseStatus(HttpStatus.CREATED)
    public Producto crear(@RequestBody Producto producto) {
        return productos.save(
            new Producto(null, producto.nombre(), producto.precio()));
    }

    @GetMapping("/info")
    public Map<String, String> info() {
        return Map.of(
            "host", System.getenv().getOrDefault("HOSTNAME", "?"),
            "java", System.getProperty("java.version"),
            "arquitectura", System.getProperty("os.arch"));
    }
}
