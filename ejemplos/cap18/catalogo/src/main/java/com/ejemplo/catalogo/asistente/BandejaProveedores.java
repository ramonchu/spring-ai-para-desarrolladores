package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.stream.Stream;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/**
 * Con el perfil bandeja: los correos de los distribuidores, cada uno por
 * el encadenado de AltaEncadenada. «serie» los procesa uno detrás de
 * otro; «paralelo», todos a la vez, un hilo virtual por correo; los dos
 * escriben por cada correo el camino que tomó, las llamadas al modelo,
 * los tokens y el tiempo, con el total. «comprobar» extrae la ficha de
 * cada correo con FichasComprobadas, también un hilo virtual por correo,
 * y escribe sus rondas. Detrás de la orden, los ficheros de correos/ que
 * se quieren; sin ninguno, todos.
 */
@Component
@Profile("bandeja")
public class BandejaProveedores implements CommandLineRunner {

    static final Locale ES = Locale.of("es", "ES");

    /** Correo, camino, llamadas, tokens de entrada y de salida, segundos. */
    static final String FILA = "%-17s%-17s%8s%9s%8s%10s%n";

    static final int ANCHO = 80;

    /** Lo que pasó con un correo: su resultado o el error, y lo que costó. */
    record Hecho(String correo, AltaEncadenada.Resultado resultado,
            String error, Cuenta.Coste coste, long milisegundos) {
    }

    private final AltaEncadenada encadenado;
    private final FichasComprobadas comprobadas;
    private final Path correos;
    private final String usuario;
    private final LimitePorMinuto limite;

    public BandejaProveedores(AltaEncadenada encadenado,
            FichasComprobadas comprobadas,
            @Value("${asistente.documentos.carpeta}") String documentos,
            @Value("${asistente.bandeja.usuario}") String usuario,
            LimitePorMinuto limite) {
        this.encadenado = encadenado;
        this.comprobadas = comprobadas;
        this.correos = Path.of(documentos, "correos");
        this.usuario = usuario;
        this.limite = limite;
    }

    @Override
    public void run(String... args) throws IOException {
        // Spring Boot pasa también las opciones, como la del perfil.
        List<String> argumentos = Arrays.stream(args)
            .filter(a -> !a.startsWith("--"))
            .toList();
        String orden = argumentos.isEmpty() ? "" : argumentos.getFirst();
        List<Path> elegidos = elegir(argumentos.stream().skip(1).toList());
        switch (orden) {
            case "serie" -> imprimir("en serie", elegidos, enSerie(elegidos));
            case "paralelo" -> imprimir("en paralelo, un hilo virtual por"
                + " correo", elegidos, enParalelo(elegidos));
            case "comprobar" -> comprobar(elegidos);
            default -> System.out.println("Orden desconocida: «" + orden
                + "». Las órdenes son serie, paralelo y comprobar.");
        }
    }

    /** Los correos pedidos, o todos los .txt de correos/, por su nombre. */
    List<Path> elegir(List<String> nombres) throws IOException {
        if (!nombres.isEmpty()) {
            return nombres.stream().map(correos::resolve).toList();
        }
        try (Stream<Path> todos = Files.list(correos)) {
            return todos.filter(p -> p.toString().endsWith(".txt"))
                .sorted()
                .toList();
        }
    }

    /** Lo que pasó con cada correo y lo que tardaron todos. */
    record Tanda(List<Hecho> hechos, long milisegundos) {
    }

    /** Uno detrás de otro, en este hilo. */
    Tanda enSerie(List<Path> elegidos) {
        long inicio = System.nanoTime();
        List<Hecho> hechos = new ArrayList<>();
        for (Path correo : elegidos) {
            hechos.add(procesar(correo));
        }
        return new Tanda(hechos, (System.nanoTime() - inicio) / 1_000_000);
    }

    /** Todos a la vez: un hilo virtual por correo; close() espera a todos. */
    Tanda enParalelo(List<Path> elegidos) {
        long inicio = System.nanoTime();
        List<Future<Hecho>> futuros;
        try (var hilos = Executors.newVirtualThreadPerTaskExecutor()) {
            futuros = elegidos.stream()
                .map(correo -> hilos.submit(() -> procesar(correo)))
                .toList();
        }
        List<Hecho> hechos = futuros.stream().map(Future::resultNow).toList();
        return new Tanda(hechos, (System.nanoTime() - inicio) / 1_000_000);
    }

    /** Un correo por los cuatro pasos, con su propia cuenta. */
    Hecho procesar(Path correo) {
        var cuenta = new Cuenta();
        long inicio = System.nanoTime();
        AltaEncadenada.Resultado resultado = null;
        String error = null;
        try {
            String texto = Files.readString(correo);
            resultado = ScopedValue.where(Cuenta.ACTUAL, cuenta)
                .call(() -> encadenado.procesar(texto, usuario));
        } catch (IOException | RuntimeException e) {
            error = causa(e);
        }
        return new Hecho(correo.getFileName().toString(), resultado, error,
            cuenta.coste(), (System.nanoTime() - inicio) / 1_000_000);
    }

    void imprimir(String como, List<Path> elegidos, Tanda tanda) {
        System.out.printf(ES, "Bandeja de distribuidores %s: %s%n", como,
            correos(elegidos.size()));
        System.out.println(semaforo());
        System.out.println();
        System.out.printf(ES, FILA, "Correo", "Camino", "Llamadas", "Entrada",
            "Salida", "Segundos");
        var total = new Cuenta.Coste(0, 0, 0);
        long suma = 0;
        for (Hecho h : tanda.hechos()) {
            System.out.printf(ES, FILA, h.correo(), camino(h),
                h.coste().llamadas(), h.coste().tokensEntrada(),
                h.coste().tokensSalida(), segundos(h.milisegundos()));
            total = total.mas(h.coste());
            suma += h.milisegundos();
        }
        System.out.printf(ES, FILA, "Total", "", total.llamadas(),
            total.tokensEntrada(), total.tokensSalida(),
            segundos(tanda.milisegundos()));
        System.out.printf(ES, "Suma de los segundos de cada correo: %s%n",
            segundos(suma));
        System.out.printf(ES, "Llamadas que esperaron al semáforo: %d%n",
            limite.esperas());
        System.out.println();
        System.out.println("Lo que dejó cada correo:");
        for (Hecho h : tanda.hechos()) {
            System.out.print(envolver(String.format(ES, "%-17s%s", h.correo(),
                detalle(h)), " ".repeat(17)));
        }
    }

    /** La ficha de un correo con sus rondas, o el error, y lo que costó. */
    record Comprobado(String correo, FichasComprobadas.Resultado resultado,
            String error, Cuenta.Coste coste, long milisegundos) {
    }

    /** Una ficha comprobada por correo, todos a la vez, como en paralelo. */
    void comprobar(List<Path> elegidos) {
        System.out.printf(ES, "Fichas con comprobación, en paralelo: %s, tope"
            + " de %d rondas%n", correos(elegidos.size()),
            FichasComprobadas.TOPE_RONDAS);
        System.out.println(semaforo());
        long inicio = System.nanoTime();
        List<Future<Comprobado>> futuros;
        try (var hilos = Executors.newVirtualThreadPerTaskExecutor()) {
            futuros = elegidos.stream()
                .map(correo -> hilos.submit(() -> comprobar(correo)))
                .toList();
        }
        long milisegundos = (System.nanoTime() - inicio) / 1_000_000;
        var total = new Cuenta.Coste(0, 0, 0);
        int completas = 0;
        for (Comprobado c : futuros.stream().map(Future::resultNow).toList()) {
            System.out.println();
            imprimir(c);
            total = total.mas(c.coste());
            completas += c.resultado() != null && c.resultado().completa() ? 1 : 0;
        }
        System.out.println();
        System.out.printf(ES, "Llamadas que esperaron al semáforo: %d%n",
            limite.esperas());
        System.out.print(envolver(String.format(ES, "Total: %d de %d fichas"
            + " dadas por buenas; llamadas: %d; tokens: %d de entrada y %d de"
            + " salida; %s s", completas, elegidos.size(), total.llamadas(),
            total.tokensEntrada(), total.tokensSalida(),
            segundos(milisegundos)), "  "));
    }

    Comprobado comprobar(Path correo) {
        var cuenta = new Cuenta();
        long inicio = System.nanoTime();
        FichasComprobadas.Resultado resultado = null;
        String error = null;
        try {
            String texto = Files.readString(correo);
            resultado = ScopedValue.where(Cuenta.ACTUAL, cuenta)
                .call(() -> comprobadas.extraer(texto));
        } catch (IOException | RuntimeException e) {
            error = causa(e);
        }
        return new Comprobado(correo.getFileName().toString(), resultado,
            error, cuenta.coste(), (System.nanoTime() - inicio) / 1_000_000);
    }

    void imprimir(Comprobado c) {
        Cuenta.Coste coste = c.coste();
        FichasComprobadas.Resultado r = c.resultado();
        String como = r == null ? "error"
            : (r.completa() ? "dada por buena" : "sin dar por buena") + " tras "
                + r.rondas().size() + " de " + FichasComprobadas.TOPE_RONDAS
                + " rondas";
        System.out.print(envolver(String.format(ES, "%s: %s; llamadas: %d;"
            + " tokens: %d de entrada y %d de salida; %s s", c.correo(), como,
            coste.llamadas(), coste.tokensEntrada(), coste.tokensSalida(),
            segundos(c.milisegundos())), "  "));
        if (r == null) {
            System.out.print(envolver("  " + c.error(), "    "));
            return;
        }
        for (FichasComprobadas.Ronda ronda : r.rondas()) {
            String ficha = ronda.ficha() == null
                ? "sin ficha: no pasa la validación"
                : ronda.ficha().toString();
            System.out.print(envolver("  ronda " + ronda.numero() + ": " + ficha,
                "    "));
            if (ronda.fallos().isEmpty()) {
                System.out.println("    sin fallos");
            }
            for (String fallo : ronda.fallos()) {
                System.out.print(envolver("    - " + fallo, "      "));
            }
        }
    }

    String semaforo() {
        return limite.porMinuto() > 0
            ? "Semáforo: " + limite.porMinuto() + " llamadas al modelo por minuto"
            : "Sin semáforo: las llamadas al modelo no esperan";
    }

    static String correos(int cuantos) {
        return cuantos == 1 ? "1 correo" : cuantos + " correos";
    }

    static String camino(Hecho h) {
        if (h.resultado() == null) {
            return "error";
        }
        return switch (h.resultado().camino()) {
            case no_es_oferta -> "no es una oferta";
            case ficha_no_valida -> "ficha no válida";
            case ya_existe -> "ya existe";
            case sin_precio -> "sin precio";
            case alta_pendiente -> "alta pendiente";
            case ya_resuelta -> "ya resuelta";
        };
    }

    static String detalle(Hecho h) {
        AltaEncadenada.Resultado r = h.resultado();
        if (r == null) {
            return h.error();
        }
        return switch (r.camino()) {
            case ya_existe -> "producto " + r.existente().id() + ", "
                + r.existente().nombre();
            case alta_pendiente, ya_resuelta ->
                "alta " + r.alta().id().toString().substring(0, 8)
                    + ", " + r.alta().estado() + ", " + r.ficha().nombre();
            default -> r.motivo();
        };
    }

    /** La excepción de más abajo: su clase y su mensaje. */
    static String causa(Throwable e) {
        Throwable raiz = e;
        while (raiz.getCause() != null && raiz.getCause() != raiz) {
            raiz = raiz.getCause();
        }
        return raiz.getClass().getSimpleName() + ": " + raiz.getMessage();
    }

    static String segundos(long milisegundos) {
        return String.format(ES, "%.1f", milisegundos / 1000.0);
    }

    /**
     * El texto en líneas de ANCHO caracteres como mucho, cortadas entre
     * palabras; las que siguen a la primera, con la sangría.
     */
    static String envolver(String texto, String sangria) {
        String plano = texto.replace('\n', ' ');
        int inicio = 0;
        while (inicio < plano.length() && plano.charAt(inicio) == ' ') {
            inicio++;
        }
        var lineas = new StringBuilder();
        var linea = new StringBuilder(plano.substring(0, inicio));
        boolean vacia = true;
        // Cada palabra vacía es un espacio de más: se conservan los del formato.
        for (String palabra : plano.substring(inicio).split(" ", -1)) {
            if (palabra.isEmpty()) {
                if (!vacia) {
                    linea.append(' ');
                }
                continue;
            }
            if (!vacia && linea.length() + 1 + palabra.length() > ANCHO) {
                lineas.append(linea).append('\n');
                linea = new StringBuilder(sangria);
                vacia = true;
            }
            if (!vacia) {
                linea.append(' ');
            }
            linea.append(palabra);
            vacia = false;
        }
        return lineas.append(linea).append('\n').toString();
    }
}
