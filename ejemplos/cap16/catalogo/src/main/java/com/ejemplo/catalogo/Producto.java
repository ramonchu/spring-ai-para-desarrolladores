package com.ejemplo.catalogo;

import org.springframework.data.annotation.Id;

public record Producto(@Id Long id, String nombre, double precio) {
}
