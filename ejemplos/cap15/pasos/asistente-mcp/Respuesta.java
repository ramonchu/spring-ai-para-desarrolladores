package com.ejemplo.asistentemcp;

import java.util.List;

/** La respuesta del modelo y las herramientas que tenía para darla. */
public record Respuesta(String texto, List<String> herramientas) {
}
