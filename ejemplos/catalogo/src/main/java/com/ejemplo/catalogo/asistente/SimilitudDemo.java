package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.function.ToDoubleBiFunction;
import java.util.stream.Collectors;
import java.util.stream.IntStream;

import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.embedding.EmbeddingResponse;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * Con el perfil similitud: los vectores de los productos y de unas
 * preguntas, y lo cerca que quedan. Con argumentos, cada uno es un
 * fichero, y pide el vector del texto que forman al ir uniéndolos.
 */
@Component
@Profile("similitud")
public class SimilitudDemo implements CommandLineRunner {

    static final Locale ES = Locale.of("es", "ES");

    static final List<String> PREGUNTAS = List.of(
        "algo para escribir",
        "ver películas",
        "llamadas por internet",
        "conectar el portátil a la tele",
        "mover el cursor sin cables");

    static final List<String> VARIANTES = List.of(
        "algo para escribir",
        "something to write with",
        "algo para escrivir");

    static final String KM87 =
        "¿Qué dice el manual del teclado sobre el KM-87?";
    static final String KM78 =
        "¿Qué dice el manual del teclado sobre el KM-78?";
    static final String TITULO = "Teclado mecánico KM-87";

    private final EmbeddingModel modelo;
    private final ProductoRepository productos;

    public SimilitudDemo(EmbeddingModel modelo,
            ProductoRepository productos) {
        this.modelo = modelo;
        this.productos = productos;
    }

    @Override
    public void run(String... args) throws IOException {
        // Spring Boot pasa también las opciones, como la del perfil.
        List<String> ficheros = Arrays.stream(args)
            .filter(a -> !a.startsWith("--"))
            .toList();
        if (!ficheros.isEmpty()) {
            unirFicheros(ficheros);
            return;
        }
        List<String> nombres = productos.findAll().stream()
            .sorted(Comparator.comparing(Producto::id))
            .map(Producto::nombre)
            .toList();

        // Todos los textos, sin repetir, en una sola petición.
        Set<String> unicos = new LinkedHashSet<>(nombres);
        unicos.addAll(PREGUNTAS);
        unicos.addAll(VARIANTES);
        unicos.addAll(List.of(KM87, KM78, TITULO));
        List<String> textos = List.copyOf(unicos);
        EmbeddingResponse respuesta = modelo.embedForResponse(textos);
        Map<String, float[]> vectores = new LinkedHashMap<>();
        for (int i = 0; i < textos.size(); i++) {
            vectores.put(textos.get(i),
                respuesta.getResults().get(i).getOutput());
        }
        float[] primero = vectores.get(nombres.get(0));
        System.out.println("Modelo: " + respuesta.getMetadata().getModel());
        System.out.printf(ES, "Una petición con %d textos y %d tokens%n",
            textos.size(),
            respuesta.getMetadata().getUsage().getPromptTokens());
        System.out.printf(ES, "Dimensión: %d; norma de «%s»: %.4f%n",
            primero.length, nombres.get(0), Distancias.norma(primero));

        System.out.println();
        System.out.println("Productos:");
        for (int j = 0; j < nombres.size(); j++) {
            System.out.println("  " + (j + 1) + " " + nombres.get(j));
        }

        System.out.println();
        System.out.println("Distancia coseno de cada pregunta a cada"
            + " producto (* la menor):");
        tabla(PREGUNTAS, nombres, vectores);

        System.out.println();
        System.out.println("Los productos, del más cercano al más lejano:");
        int ancho = ancho(PREGUNTAS);
        System.out.printf("%-" + ancho + "s%-12s%-18s%s%n",
            "", "coseno", "producto interno", "L2");
        for (String p : PREGUNTAS) {
            float[] v = vectores.get(p);
            System.out.printf("%-" + ancho + "s%-12s%-18s%s%n", p,
                orden(v, nombres, vectores, Distancias::coseno, false),
                orden(v, nombres, vectores, Distancias::productoInterno,
                    true),
                orden(v, nombres, vectores, Distancias::l2, false));
        }

        float[] p = vectores.get(PREGUNTAS.get(0));
        System.out.printf(ES, "%n«%s» y «%s»:%n  coseno %.4f, producto"
            + " interno %.4f, L2 %.4f%n", PREGUNTAS.get(0), nombres.get(0),
            Distancias.coseno(p, primero),
            Distancias.productoInterno(p, primero),
            Distancias.l2(p, primero));

        System.out.println();
        System.out.println("La misma pregunta en inglés y con una errata:");
        tabla(VARIANTES, nombres, vectores);

        System.out.println();
        System.out.println("Las dos referencias, frente al título del"
            + " manual del teclado");
        System.out.println("(«" + TITULO + "»), y entre ellas:");
        float[] titulo = vectores.get(TITULO);
        float[] km87 = vectores.get(KM87);
        float[] km78 = vectores.get(KM78);
        ancho = KM87.length() + 2;
        System.out.printf(ES, "%-" + ancho + "s%.4f%n", KM87,
            Distancias.coseno(km87, titulo));
        System.out.printf(ES, "%-" + ancho + "s%.4f%n", KM78,
            Distancias.coseno(km78, titulo));
        System.out.printf(ES, "%-" + ancho + "s%.4f%n", "KM-87 y KM-78",
            Distancias.coseno(km87, km78));
    }

    /** Cada fichero se añade al texto anterior: una petición por texto. */
    private void unirFicheros(List<String> ficheros) throws IOException {
        StringBuilder texto = new StringBuilder();
        List<String> nombres = new ArrayList<>();
        float[] anterior = null;
        for (String fichero : ficheros) {
            Path ruta = Path.of(fichero);
            texto.append(Files.readString(ruta));
            nombres.add(ruta.getFileName().toString());
            EmbeddingResponse respuesta =
                modelo.embedForResponse(List.of(texto.toString()));
            float[] vector = respuesta.getResult().getOutput();
            System.out.printf(ES, "%s%n  %d caracteres, %d tokens",
                String.join(" + ", nombres), texto.length(),
                respuesta.getMetadata().getUsage().getPromptTokens());
            if (anterior != null) {
                System.out.printf(ES, "; distancia al anterior %.4f",
                    Distancias.coseno(anterior, vector));
            }
            System.out.println();
            anterior = vector;
        }
    }

    private static void tabla(List<String> filas, List<String> nombres,
            Map<String, float[]> vectores) {
        int ancho = ancho(filas);
        StringBuilder cabecera = new StringBuilder(" ".repeat(ancho));
        for (int j = 1; j <= nombres.size(); j++) {
            cabecera.append(String.format("%-8d", j));
        }
        System.out.println(cabecera.toString().stripTrailing());
        for (String fila : filas) {
            float[] v = vectores.get(fila);
            double[] d = nombres.stream()
                .mapToDouble(n -> Distancias.coseno(v, vectores.get(n)))
                .toArray();
            int menor = IntStream.range(0, d.length)
                .reduce((a, b) -> d[a] <= d[b] ? a : b).orElseThrow();
            StringBuilder linea = new StringBuilder(
                String.format("%-" + ancho + "s", fila));
            for (int j = 0; j < d.length; j++) {
                linea.append(String.format(ES, "%-8s",
                    String.format(ES, "%.4f", d[j])
                        + (j == menor ? "*" : "")));
            }
            System.out.println(linea.toString().stripTrailing());
        }
    }

    /** Los números de los productos, ordenados por esa medida. */
    private static String orden(float[] v, List<String> nombres,
            Map<String, float[]> vectores,
            ToDoubleBiFunction<float[], float[]> medida,
            boolean mayorPrimero) {
        Comparator<Integer> porMedida = Comparator.comparingDouble(
            j -> medida.applyAsDouble(v, vectores.get(nombres.get(j))));
        return IntStream.range(0, nombres.size()).boxed()
            .sorted(mayorPrimero ? porMedida.reversed() : porMedida)
            .map(j -> String.valueOf(j + 1))
            .collect(Collectors.joining(" "));
    }

    private static int ancho(List<String> filas) {
        return filas.stream().mapToInt(String::length).max().orElse(0) + 2;
    }
}
