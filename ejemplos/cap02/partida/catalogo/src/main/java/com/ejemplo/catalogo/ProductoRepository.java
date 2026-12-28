package com.ejemplo.catalogo;

import org.springframework.data.repository.ListCrudRepository;

public interface ProductoRepository
        extends ListCrudRepository<Producto, Long> {
}
