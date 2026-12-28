package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

/**
 * Un proveedor con la API de chat de OpenAI, hecho con el HttpServer del
 * JDK: responde a cada petición lo que dice su guion («429», «200»,
 * «lento:3»...) y apunta lo que le llega. Solo para pruebas y para
 * provocar errores; no llama a ningún modelo.
 */
public class ProveedorFalso {

    public static final String CLAVE = "clave-del-proveedor-falso";
    public static final String MODELO = "modelo-de-prueba";
    public static final String RESPUESTA = "Respuesta del proveedor falso.";

    private static final Locale ES = Locale.of("es", "ES");

    private final HttpServer servidor;
    private final ExecutorService hilos = Executors.newCachedThreadPool();
    private final boolean imprimir;
    private final List<String> respuestas = new ArrayList<>();
    private List<String> guion = List.of("200");
    private long primera = -1;

    public ProveedorFalso(int puerto, boolean imprimir) throws IOException {
        this.imprimir = imprimir;
        this.servidor = HttpServer.create(
            new InetSocketAddress("127.0.0.1", puerto), 0);
        servidor.createContext("/", this::atender);
        servidor.setExecutor(hilos);
        servidor.start();
    }

    /** java ProveedorFalso.java <puerto> <respuesta>... */
    public static void main(String[] args) throws IOException {
        var proveedor = new ProveedorFalso(Integer.parseInt(args[0]), true);
        proveedor.responder(Arrays.copyOfRange(args, 1, args.length));
        System.out.println("Proveedor falso en " + proveedor.url()
            + "; responde, por orden: " + String.join(", ", proveedor.guion)
            + " (la última se repite).");
    }

    public synchronized void responder(String... guion) {
        this.guion = List.of(guion);
        this.respuestas.clear();
        this.primera = -1;
    }

    /** Lo que respondió a cada POST /v1/chat/completions, por orden. */
    public synchronized List<String> respuestas() {
        return List.copyOf(respuestas);
    }

    public String url() {
        return "http://127.0.0.1:" + servidor.getAddress().getPort() + "/v1";
    }

    public void parar() {
        servidor.stop(0);
        hilos.shutdownNow();
    }

    private void atender(HttpExchange intercambio) throws IOException {
        String ruta = intercambio.getRequestMethod() + " "
            + intercambio.getRequestURI().getPath();
        String pedido = new String(intercambio.getRequestBody().readAllBytes(),
            StandardCharsets.UTF_8);
        String clave = intercambio.getRequestHeaders()
            .getFirst("Authorization");
        if (ruta.equals("GET /v1/models")) {
            enviar(intercambio, 200, LISTA, null);
            anotar(ruta + " → 200 (la lista de modelos)");
            return;
        }
        if (!ruta.equals("POST /v1/chat/completions")) {
            enviar(intercambio, 404, error("No existe " + ruta), null);
            anotar(ruta + " → 404");
            return;
        }
        if (!("Bearer " + CLAVE).equals(clave)) {
            String motivo = clave == null ? "sin clave" : "clave que no vale";
            anotar(ruta + ", " + motivo + " → 401", "401");
            enviar(intercambio, 401,
                error("La clave no vale para el proveedor falso"), null);
            return;
        }
        String paso = siguiente();
        if (paso.startsWith("lento:")) {
            int segundos = Integer.parseInt(paso.substring(6));
            anotar(ruta + " → 200 dentro de " + segundos + " s", paso);
            dormir(segundos);
            enviar(intercambio, 200, completada(pedido), null);
        } else if (paso.equals("200")) {
            anotar(ruta + " → 200", paso);
            enviar(intercambio, 200, completada(pedido), null);
        } else {
            String[] partes = paso.split(":");
            int codigo = Integer.parseInt(partes[0]);
            String espera = partes.length > 1 ? partes[1] : null;
            String cabecera =
                espera == null ? "" : " (Retry-After: " + espera + ")";
            anotar(ruta + " → " + codigo + cabecera, paso);
            enviar(intercambio, codigo,
                error("Error " + codigo + " del proveedor falso"), espera);
        }
    }

    private synchronized String siguiente() {
        return guion.get(Math.min(respuestas.size(), guion.size() - 1));
    }

    private void anotar(String linea) {
        anotar(linea, null);
    }

    private synchronized void anotar(String linea, String respuesta) {
        long ahora = System.nanoTime();
        if (primera < 0) {
            primera = ahora;
        }
        if (respuesta != null) {
            respuestas.add(respuesta);
        }
        if (imprimir) {
            System.out.printf(ES, "%6.1f s  %s%n",
                (ahora - primera) / 1e9, linea);
        }
    }

    private static void enviar(HttpExchange intercambio, int codigo,
            String cuerpo, String retryAfter) throws IOException {
        byte[] bytes = cuerpo.getBytes(StandardCharsets.UTF_8);
        intercambio.getResponseHeaders()
            .add("Content-Type", "application/json");
        if (retryAfter != null) {
            intercambio.getResponseHeaders().add("Retry-After", retryAfter);
        }
        try (intercambio) {
            intercambio.sendResponseHeaders(codigo, bytes.length);
            intercambio.getResponseBody().write(bytes);
        } catch (IOException e) {
            // quien pidió ya ha cerrado la conexión (tiempo agotado)
        }
    }

    private static void dormir(int segundos) {
        try {
            Thread.sleep(segundos * 1000L);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    private static String completada(String pedido) {
        return """
            {"id": "falso-1", "object": "chat.completion", "created": %d,
             "model": "%s",
             "choices": [{"index": 0, "finish_reason": "stop",
               "message": {"role": "assistant", "content": "%s"}}],
             "usage": {"prompt_tokens": 0, "completion_tokens": 0,
               "total_tokens": 0}}"""
            .formatted(Instant.now().getEpochSecond(), modelo(pedido),
                RESPUESTA);
    }

    private static String modelo(String pedido) {
        int campo = pedido.indexOf("\"model\"");
        if (campo < 0) {
            return MODELO;
        }
        int inicio = pedido.indexOf('"', pedido.indexOf(':', campo)) + 1;
        return pedido.substring(inicio, pedido.indexOf('"', inicio));
    }

    private static String error(String mensaje) {
        return "{\"error\": {\"message\": \"" + mensaje + "\"}}";
    }

    private static final String LISTA = """
        {"data": [{"id": "%s",
          "canonical_slug": "proveedor-falso/%s-20261224"}]}"""
        .formatted(MODELO, MODELO);
}
