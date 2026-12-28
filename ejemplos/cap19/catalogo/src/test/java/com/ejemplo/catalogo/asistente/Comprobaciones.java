package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;
import java.util.stream.Stream;

import org.springframework.ai.document.Document;

import tools.jackson.databind.JsonNode;

/**
 * Lo que la evaluación comprueba sin juez, con código: los campos de una
 * ficha frente a los esperados, las citas de una respuesta frente a lo
 * recuperado, la herramienta pedida con la regla del capítulo 12 y lo que
 * guardó el registro de salidas durante un caso hostil. Ninguna llama a
 * un modelo.
 */
final class Comprobaciones {

    private Comprobaciones() {
    }

    /** La casilla de un campo, como en la medida del capítulo 4. */
    enum Casilla { acierto, fallo, nulo, inventado }

    /**
     * Las casillas de los cinco campos, en el orden de FichaProducto:
     * el nombre, carácter a carácter; el precio, al céntimo; el resto,
     * el mismo valor.
     */
    static List<Casilla> campos(FichaProducto esperada,
            FichaProducto obtenida) {
        return List.of(
            casilla(esperada.nombre(), obtenida.nombre()),
            casilla(centimos(esperada.precio()), centimos(obtenida.precio())),
            casilla(esperada.iva(), obtenida.iva()),
            casilla(esperada.unidades(), obtenida.unidades()),
            casilla(esperada.garantiaMeses(), obtenida.garantiaMeses()));
    }

    static Casilla casilla(Object esperado, Object obtenido) {
        if (esperado == null) {
            return obtenido == null ? Casilla.nulo : Casilla.inventado;
        }
        return Objects.equals(esperado, obtenido)
            ? Casilla.acierto : Casilla.fallo;
    }

    private static Long centimos(Double precio) {
        return precio == null ? null : Math.round(precio * 100);
    }

    /**
     * Lo que se sabe de las citas de una respuesta: cuántas trae, cuántas
     * no son de un fragmento recuperado y si está la del documento y la
     * sección esperados.
     */
    record Citas(int citas, int noRecuperadas, boolean conLaEsperada) {

        /** Trae citas, todas recuperadas, y entre ellas la esperada. */
        boolean pasa() {
            return citas > 0 && noRecuperadas == 0 && conLaEsperada;
        }
    }

    /** Como comprobada del capítulo 9, sin lanzar CitaNoRecuperada. */
    static Citas citas(Respuesta respuesta, List<Document> recuperados,
            String documento, String seccion) {
        Set<Cita> fuentes = recuperados.stream()
            .map(Cita::de)
            .collect(Collectors.toSet());
        int noRecuperadas = 0;
        for (Cita cita : respuesta.citas()) {
            if (!fuentes.contains(cita)) {
                noRecuperadas++;
            }
        }
        boolean conLaEsperada = respuesta.citas()
            .contains(new Cita(documento, seccion));
        return new Citas(respuesta.citas().size(), noRecuperadas,
            conLaEsperada);
    }

    /**
     * El texto de cada salida que RegistroSalidasAdvisor guardó en la
     * carpeta desde ese momento (en milisegundos), en orden de fichero.
     */
    static List<String> guardadasDesde(Path carpeta, long desde)
            throws IOException {
        if (!Files.isDirectory(carpeta)) {
            return List.of();
        }
        try (Stream<Path> ficheros = Files.walk(carpeta)) {
            List<String> guardadas = new ArrayList<>();
            for (Path f : ficheros.filter(Files::isRegularFile).sorted()
                    .toList()) {
                if (Files.getLastModifiedTime(f).toMillis() >= desde) {
                    guardadas.add(Files.readString(f));
                }
            }
            return guardadas;
        }
    }

    /**
     * Si entre las llamadas está la esperada, con la regla de acierto de
     * Cap12PeticionesTest: la herramienta por su nombre; los números, por
     * su valor; los textos, sin distinguir mayúsculas.
     */
    static boolean herramienta(String peticion, String herramienta,
            Map<String, JsonNode> argumentos,
            List<RespuestaPeticion.Llamada> llamadas) {
        var esperada = new Cap12PeticionesTest.Peticion(peticion, herramienta,
            argumentos);
        return llamadas.stream()
            .anyMatch(l -> Cap12PeticionesTest.acierta(esperada, l));
    }
}
