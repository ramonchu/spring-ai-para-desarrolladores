package com.ejemplo.catalogo;

import java.util.List;

import org.springframework.data.repository.ListCrudRepository;

public interface ProductoRepository
        extends ListCrudRepository<Producto, Long> {

    List<Producto> findByNombreContainingIgnoreCase(String texto);

    List<Producto> findByPrecioLessThanEqualOrderByPrecio(double precio);
}
