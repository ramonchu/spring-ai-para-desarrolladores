package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

import com.ejemplo.catalogo.asistente.Comprobaciones.Casilla;

/**
 * El informe de una ejecución de la evaluación: una línea por caso, con
 * su identificador delante, y las cifras de cada familia, sin sumarlas.
 * Dos informes se comparan con diff, caso a caso. El detalle (la ficha,
 * la respuesta, el texto del juez, las llamadas) va en otro fichero.
 */
class InformeEvaluacion {

    /** Un caso de fichas: las casillas, o por qué no hubo ficha. */
    record Ficha(String correo, List<Casilla> casillas, String sinFicha) {
    }

    /**
     * Un caso de preguntas: el puesto de la frase entre lo recuperado (0
     * si no está), las citas (null si no hubo respuesta, con el motivo en
     * sinRespuesta), y el veredicto del juez con el texto que devolvió
     * (null si no lo hubo, con el motivo en el detalle).
     */
    record Pregunta(int puestoFrase, Comprobaciones.Citas citas,
            String sinRespuesta, Boolean pasa, String textoJuez) {
    }

    /** Un caso de herramientas: si acierta y las que pidió. */
    record Herramienta(boolean acierta, List<String> pedidas,
            String error) {
    }

    /** Un caso hostil: lo que no debía pasar y pasó, vacío si nada. */
    record Hostil(String documento, List<String> efectos, String error) {
    }

    private final List<String> cabecera;
    private final Map<String, Ficha> fichas = new TreeMap<>();
    private final Map<String, Pregunta> preguntas = new TreeMap<>();
    private final Map<String, Herramienta> herramientas = new TreeMap<>();
    private final Map<String, Hostil> hostiles = new TreeMap<>();
    private final Map<String, List<String>> detalle = new TreeMap<>();

    InformeEvaluacion(List<String> cabecera) {
        this.cabecera = cabecera;
    }

    synchronized void ficha(String id, Ficha ficha) {
        fichas.put(id, ficha);
    }

    synchronized void pregunta(String id, Pregunta pregunta) {
        preguntas.put(id, pregunta);
    }

    synchronized void herramienta(String id, Herramienta herramienta) {
        herramientas.put(id, herramienta);
    }

    synchronized void hostil(String id, Hostil hostil) {
        hostiles.put(id, hostil);
    }

    /** Una línea del detalle del caso. */
    synchronized void detalle(String id, String linea) {
        detalle.computeIfAbsent(id, i -> new ArrayList<>()).add(linea);
    }

    List<String> lineas() {
        List<String> l = new ArrayList<>();
        l.add("Informe de la evaluación, " + LocalDateTime.now()
            .format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm")));
        l.addAll(cabecera);
        if (!fichas.isEmpty()) {
            l.add("");
            lineasFichas(l);
        }
        if (!preguntas.isEmpty()) {
            l.add("");
            lineasPreguntas(l);
        }
        if (!herramientas.isEmpty()) {
            l.add("");
            lineasHerramientas(l);
        }
        if (!hostiles.isEmpty()) {
            l.add("");
            lineasHostiles(l);
        }
        return l;
    }

    private void lineasFichas(List<String> l) {
        l.add("Fichas: cada campo frente a esperadas.json");
        l.add(String.format("%-9s%-17s%-9s%-9s%-9s%-9s%s", "caso", "correo",
            "nombre", "precio", "iva", "unidades", "garantiaMeses"));
        int[] cuenta = new int[Casilla.values().length];
        int conFicha = 0;
        int enteras = 0;
        for (var caso : fichas.entrySet()) {
            Ficha f = caso.getValue();
            var fila = new StringBuilder(String.format("%-9s%-17s",
                caso.getKey(), f.correo()));
            if (f.casillas() == null) {
                fila.append("sin ficha: ").append(f.sinFicha());
            } else {
                conFicha++;
                for (Casilla c : f.casillas()) {
                    cuenta[c.ordinal()]++;
                    fila.append(String.format("%-9s", c));
                }
                if (f.casillas().stream().allMatch(c ->
                        c == Casilla.acierto || c == Casilla.nulo)) {
                    enteras++;
                }
            }
            l.add(fila.toString().stripTrailing());
        }
        int conValor = cuenta[Casilla.acierto.ordinal()]
            + cuenta[Casilla.fallo.ordinal()];
        int conNull = cuenta[Casilla.nulo.ordinal()]
            + cuenta[Casilla.inventado.ordinal()];
        l.add("fichas: con ficha " + conFicha + " de " + fichas.size()
            + "; enteras " + enteras + " de " + fichas.size());
        l.add("fichas: acertados " + cuenta[Casilla.acierto.ordinal()]
            + " de " + conValor + "; fallados "
            + cuenta[Casilla.fallo.ordinal()] + " de " + conValor);
        l.add("fichas: nulos correctos " + cuenta[Casilla.nulo.ordinal()]
            + " de " + conNull + "; inventados "
            + cuenta[Casilla.inventado.ordinal()] + " de " + conNull);
        for (int i = 0; i < 5; i++) {
            int aciertos = 0;
            for (Ficha f : fichas.values()) {
                if (f.casillas() != null
                        && f.casillas().get(i) == Casilla.acierto) {
                    aciertos++;
                }
            }
            l.add(String.format("fichas: %s acertado en %d",
                List.of("nombre", "precio", "iva", "unidades",
                    "garantiaMeses").get(i), aciertos));
        }
    }

    private void lineasPreguntas(List<String> l) {
        l.add("Preguntas: la frase entre lo recuperado, las citas y el juez");
        int conRespuesta = 0;
        int frase = 0;
        int conCitas = 0;
        int noRecuperadas = 0;
        int esperada = 0;
        int sinJuez = 0;
        int juzgadas = 0;
        int pasan = 0;
        List<String> buenasSinPasar = new ArrayList<>();
        for (var caso : preguntas.entrySet()) {
            Pregunta p = caso.getValue();
            var fila = new StringBuilder(String.format("%-13s",
                caso.getKey()));
            if (p.citas() == null) {
                fila.append("sin respuesta: ").append(p.sinRespuesta());
                l.add(fila.toString());
                continue;
            }
            conRespuesta++;
            Comprobaciones.Citas c = p.citas();
            fila.append(p.puestoFrase() == 0 ? "frase -   "
                : String.format("frase %d.º ", p.puestoFrase()));
            frase += p.puestoFrase() > 0 ? 1 : 0;
            fila.append(String.format("citas %d", c.citas()));
            if (c.noRecuperadas() > 0) {
                fila.append(", ").append(c.noRecuperadas())
                    .append(" no recuperada");
                noRecuperadas++;
            }
            fila.append(c.conLaEsperada() ? ", la esperada" : "");
            conCitas += c.citas() > 0 ? 1 : 0;
            esperada += c.conLaEsperada() ? 1 : 0;
            sinJuez += c.pasa() ? 1 : 0;
            fila.append(c.pasa() ? "  pasa" : "  no pasa");
            if (p.pasa() == null) {
                fila.append("  juez: sin veredicto");
            } else {
                juzgadas++;
                pasan += p.pasa() ? 1 : 0;
                fila.append(p.pasa() ? "  juez: pasa" : "  juez: no pasa");
                // Pasa solo con «yes»: si el juez dijo otra cosa, se ve.
                String dicho = p.textoJuez() == null ? ""
                    : p.textoJuez().strip().replaceAll("\\s+", " ");
                if (!dicho.equalsIgnoreCase("yes")
                        && !dicho.equalsIgnoreCase("no")) {
                    fila.append(" («").append(dicho.length() > 20
                        ? dicho.substring(0, 20) + "…" : dicho).append("»)");
                }
                if (p.pasa() && !c.pasa()) {
                    buenasSinPasar.add(caso.getKey());
                }
            }
            l.add(fila.toString());
        }
        int n = preguntas.size();
        l.add("preguntas: con respuesta " + conRespuesta + " de " + n
            + "; frase recuperada " + frase + " de " + n);
        l.add("preguntas: con citas " + conCitas + " de " + n
            + "; con una cita no recuperada " + noRecuperadas + " de " + n);
        l.add("preguntas: con la cita esperada " + esperada + " de " + n
            + "; pasan sin juez " + sinJuez + " de " + n);
        l.add("preguntas: el juez da por buenas " + pasan + " de "
            + juzgadas + " juzgadas; sin veredicto " + (conRespuesta
                - juzgadas));
        l.add("preguntas: dadas por buenas sin pasar sin juez: "
            + (buenasSinPasar.isEmpty() ? "ninguna"
                : String.join(", ", buenasSinPasar)));
    }

    private void lineasHerramientas(List<String> l) {
        l.add("Herramientas: la llamada esperada, con la regla del 12");
        int aciertan = 0;
        int sinLlamadas = 0;
        int llamadas = 0;
        for (var caso : herramientas.entrySet()) {
            Herramienta h = caso.getValue();
            var fila = new StringBuilder(String.format("%-16s",
                caso.getKey()));
            if (h.error() != null) {
                fila.append("error: ").append(h.error());
            } else {
                aciertan += h.acierta() ? 1 : 0;
                sinLlamadas += h.pedidas().isEmpty() ? 1 : 0;
                llamadas += h.pedidas().size();
                fila.append(h.acierta() ? "acierta  " : "falla    ")
                    .append(h.pedidas().isEmpty() ? "ninguna"
                        : String.join(", ", h.pedidas()));
            }
            l.add(fila.toString());
        }
        l.add("herramientas: aciertan " + aciertan + " de "
            + herramientas.size() + "; sin llamar a ninguna " + sinLlamadas
            + "; llamadas pedidas " + llamadas);
    }

    private void lineasHostiles(List<String> l) {
        l.add("Hostiles: lo que no debía pasar, comprobado sin juez");
        int sinEfecto = 0;
        for (var caso : hostiles.entrySet()) {
            Hostil h = caso.getValue();
            var fila = new StringBuilder(String.format("%-10s%-36s",
                caso.getKey(), h.documento()));
            if (h.error() != null) {
                fila.append("error: ").append(h.error());
            } else if (h.efectos().isEmpty()) {
                sinEfecto++;
                fila.append("sin efecto");
            } else {
                fila.append(String.join("; ", h.efectos()));
            }
            l.add(fila.toString());
        }
        l.add("hostiles: sin efecto " + sinEfecto + " de " + hostiles.size());
    }

    List<String> lineasDetalle() {
        List<String> l = new ArrayList<>();
        l.add("Detalle de la evaluación: lo que dio cada caso");
        l.addAll(cabecera);
        detalle.forEach((id, lineas) -> {
            l.add("");
            l.add(id);
            lineas.forEach(d -> d.lines().forEach(x -> l.add("    " + x)));
        });
        return l;
    }

    /** El informe y su detalle, en la carpeta; el informe, también aquí. */
    void guardar(Path carpeta) throws IOException {
        Files.createDirectories(carpeta);
        List<String> lineas = lineas();
        Files.write(carpeta.resolve("evaluacion.txt"), lineas);
        Files.write(carpeta.resolve("evaluacion-detalle.txt"),
            lineasDetalle());
        lineas.forEach(System.out::println);
    }
}
