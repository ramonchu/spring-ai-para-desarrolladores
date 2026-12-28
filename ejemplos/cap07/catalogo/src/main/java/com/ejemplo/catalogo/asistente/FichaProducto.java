package com.ejemplo.catalogo.asistente;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.PositiveOrZero;

public record FichaProducto(
        @NotBlank(message = "no puede ir vacío")
        String nombre,

        @Schema(nullable = true)
        @Positive(message = "tiene que ser mayor que 0")
        Double precio,

        @Schema(nullable = true)
        Iva iva,

        @Schema(nullable = true)
        @PositiveOrZero(message = "no puede ser negativo")
        Integer unidades,

        @Schema(nullable = true)
        @Positive(message = "tiene que ser mayor que 0")
        Integer garantiaMeses) {

    public enum Iva { incluido, aparte }
}
