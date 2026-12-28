package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

import org.springframework.ai.document.Document;

/**
 * Lo que anota la medida de la recuperación: por columna, el puesto de
 * cada pregunta, lo que se ha contado (búsquedas, llamadas) y notas por
 * pregunta; y el informe que lo resume en una tabla.
 */
class InformeRecuperacion {

    private final List<String> preguntas;
    private final int topK;
    private final Map<String, String> leyenda = new LinkedHashMap<>();
    private final Map<String, Map<Integer, Integer>> puestos =
        new LinkedHashMap<>();
    private final Map<String, Map<String, Integer>> cuentas =
        new LinkedHashMap<>();
    private final Map<Integer, List<String>> notas = new TreeMap<>();

    InformeRecuperacion(List<String> preguntas, int topK) {
        this.preguntas = preguntas;
        this.topK = topK;
    }

    /** El puesto del primer fragmento con la frase; 0 si no sale. */
    static int puesto(List<Document> recuperados, String frase) {
        for (int i = 0; i < recuperados.size(); i++) {
            // La frase puede partirse en dos líneas del fragmento.
            String texto = recuperados.get(i).getText()
                .replaceAll("\\s+", " ");
            if (texto.contains(frase)) {
                return i + 1;
            }
        }
        return 0;
    }

    /** Una columna nueva: van en la tabla en el orden en que se declaran. */
    void columna(String nombre, String descripcion) {
        leyenda.put(nombre, descripcion);
        puestos.put(nombre, new TreeMap<>());
        cuentas.put(nombre, new LinkedHashMap<>());
    }

    synchronized void anotar(String columna, int pregunta, int puesto) {
        puestos.get(columna).put(pregunta, puesto);
    }

    void contar(String columna, String que) {
        sumar(columna, que, 1);
    }

    synchronized void sumar(String columna, String que, int cuantos) {
        cuentas.get(columna).merge(que, cuantos, Integer::sum);
    }

    synchronized void nota(int pregunta, String texto) {
        notas.computeIfAbsent(pregunta, n -> new ArrayList<>()).add(texto);
    }

    List<String> lineas() {
        List<String> lineas = new ArrayList<>();
        lineas.add("Medida de la recuperación, " + LocalDateTime.now()
            .format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm")));
        lineas.add("Puesto del primer fragmento recuperado con la frase de"
            + " cada pregunta");
        lineas.add("(topK " + topK + "; «-»: no sale entre los " + topK
            + " primeros)");
        lineas.add("");
        var medidas = puestos.entrySet().stream()
            .filter(c -> !c.getValue().isEmpty())
            .toList();
        StringBuilder cabecera = new StringBuilder("    ");
        medidas.forEach(c ->
            cabecera.append(String.format("%12s", c.getKey())));
        lineas.add(cabecera.toString());
        for (int n = 1; n <= preguntas.size(); n++) {
            var fila = new StringBuilder(String.format("%02d  ", n));
            for (var c : medidas) {
                Integer p = c.getValue().get(n);
                fila.append(String.format("%12s",
                    p == null ? "?" : p == 0 ? "-" : p.toString()));
            }
            lineas.add(fila.toString());
        }
        lineas.add("");
        StringBuilder primero = new StringBuilder("1.º ");
        StringBuilder entre = new StringBuilder("1-" + topK + " ");
        for (var c : medidas) {
            var valores = c.getValue().values();
            long uno = valores.stream().filter(p -> p == 1).count();
            long alguno = valores.stream().filter(p -> p > 0).count();
            String de = " de " + valores.size();
            primero.append(String.format("%12s", uno + de));
            entre.append(String.format("%12s", alguno + de));
        }
        lineas.add(primero.toString());
        lineas.add(entre.toString());
        lineas.add("");
        for (var c : medidas) {
            List<String> descripcion =
                leyenda.get(c.getKey()).lines().toList();
            lineas.add(c.getKey() + ": " + descripcion.getFirst());
            descripcion.stream().skip(1).forEach(l -> lineas.add("    " + l));
            cuentas.get(c.getKey()).forEach((que, cuantas) ->
                lineas.add("    " + cuantas + " " + que));
        }
        lineas.add("");
        for (int n = 1; n <= preguntas.size(); n++) {
            lineas.add(String.format("%02d  %s", n, preguntas.get(n - 1)));
            for (String nota : notas.getOrDefault(n, List.of())) {
                nota.lines().forEach(l -> lineas.add("      " + l));
            }
        }
        return lineas;
    }

    /** Escribe el informe en el fichero y en la terminal. */
    void guardar(Path fichero) throws IOException {
        List<String> lineas = lineas();
        Files.createDirectories(fichero.getParent());
        Files.write(fichero, lineas);
        lineas.forEach(System.out::println);
    }
}
