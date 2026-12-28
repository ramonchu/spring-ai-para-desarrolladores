package com.ejemplo.catalogo.asistente;

public record FichaProducto(String nombre, Double precio, Iva iva,
        Integer unidades, Integer garantiaMeses) {

    public enum Iva { incluido, aparte }
}
