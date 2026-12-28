package com.ejemplo.catalogo.asistente;

import java.util.UUID;

/**
 * Una fila de alta_pendiente: la ficha propuesta, quién la pidió y en
 * qué quedó. productoId es el del producto creado al confirmarla.
 */
public record AltaPendiente(UUID id, String nombre, double precio,
        FichaProducto.Iva iva, Integer unidades, Integer garantiaMeses,
        String solicitante, Estado estado, Long productoId) {

    public enum Estado { pendiente, confirmada, rechazada }
}
