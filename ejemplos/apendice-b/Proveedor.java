import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.Executors;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

/**
 * El proveedor falso del apéndice B (no es código del libro): la API
 * compatible con la de OpenAI, sin modelo, sin red y sin gasto. Contesta
 * a chat (entero o por partes), a embeddings y a la lista de modelos, y
 * escribe cada petición con su método, su ruta y su cuerpo recortado.
 * Lo usan ChuletaTest y ejecutar.sh.
 *
 * Uso: java Proveedor.java <dirección> <puerto>
 */
public class Proveedor {

    static final Pattern MODELO = Pattern.compile("\"model\"\\s*:\\s*\"([^\"]+)\"");

    public static HttpServer arrancar(String direccion, int puerto)
            throws IOException {
        var servidor = HttpServer.create(
            new InetSocketAddress(direccion, puerto), 0);
        servidor.createContext("/", Proveedor::atender);
        servidor.setExecutor(Executors.newCachedThreadPool());
        servidor.start();
        return servidor;
    }

    public static void main(String[] args) throws IOException {
        arrancar(args[0], Integer.parseInt(args[1]));
    }

    static void atender(HttpExchange intercambio) throws IOException {
        String pedido = new String(intercambio.getRequestBody().readAllBytes(),
            StandardCharsets.UTF_8);
        String ruta = intercambio.getRequestURI().getPath();
        System.out.println(intercambio.getRequestMethod() + " " + ruta + " "
            + pedido.substring(0, Math.min(pedido.length(), 300)));
        System.out.flush();
        String tipo = "application/json";
        String cuerpo;
        if (ruta.endsWith("/models")) {
            cuerpo = "{\"data\": []}";
        } else if (ruta.endsWith("/embeddings")) {
            cuerpo = embeddings(pedido);
        } else if (pedido.matches("(?s).*\"stream\"\\s*:\\s*true.*")) {
            tipo = "text/event-stream";
            cuerpo = porPartes();
        } else {
            cuerpo = chat(pedido);
        }
        byte[] bytes = cuerpo.getBytes(StandardCharsets.UTF_8);
        intercambio.getResponseHeaders().add("Content-Type", tipo);
        try (intercambio) {
            intercambio.sendResponseHeaders(200, bytes.length);
            intercambio.getResponseBody().write(bytes);
        }
    }

    /** El mismo vector, de 1.024 números, para cada texto pedido. */
    static String embeddings(String pedido) {
        int textos = 1;
        Matcher entrada = Pattern
            .compile("\"input\"\\s*:\\s*\\[(.*)\\]", Pattern.DOTALL)
            .matcher(pedido);
        if (entrada.find()) {
            Matcher texto = Pattern.compile("\"(?:[^\"\\\\]|\\\\.)*\"")
                .matcher(entrada.group(1));
            textos = (int) texto.results().count();
        }
        String vector = "[1" + ",0".repeat(1023) + "]";
        if (pedido.contains("\"base64\"")) {
            var bytes = java.nio.ByteBuffer.allocate(4096)
                .order(java.nio.ByteOrder.LITTLE_ENDIAN).putFloat(1f);
            vector = "\"" + java.util.Base64.getEncoder()
                .encodeToString(bytes.array()) + "\"";
        }
        var datos = new StringBuilder();
        for (int i = 0; i < textos; i++) {
            datos.append(i == 0 ? "" : ",")
                .append("{\"object\":\"embedding\",\"index\":").append(i)
                .append(",\"embedding\":").append(vector).append('}');
        }
        return "{\"object\":\"list\",\"model\":\"falso\",\"data\":[" + datos
            + "],\"usage\":{\"prompt_tokens\":1,\"total_tokens\":1}}";
    }

    static String porPartes() {
        String parte = "data: {\"id\":\"f\",\"object\":\"chat.completion.chunk\","
            + "\"created\":0,\"model\":\"falso\",\"choices\":[{\"index\":0,"
            + "\"delta\":{\"role\":\"assistant\",\"content\":\"%s\"},"
            + "\"finish_reason\":%s}]}\n\n";
        return parte.formatted("Hola, ", "null")
            + parte.formatted("esto es falso.", "\"stop\"")
            + "data: [DONE]\n\n";
    }

    /** Según lo que se pide, un texto, un JSON o una llamada. */
    static String chat(String pedido) {
        if (pedido.contains("consultarProducto")
                && pedido.contains("producto 3?")
                && !pedido.contains("\"role\":\"tool\"")) {
            return mensaje("null", ",\"tool_calls\":[{\"id\":\"llamada-1\","
                + "\"type\":\"function\",\"function\":{\"name\":"
                + "\"consultarProducto\",\"arguments\":\"{\\\"id\\\":3}\"}}]",
                "tool_calls");
        }
        String texto = "Respuesta del proveedor falso.";
        if (pedido.contains("Repartes una petici")
                && pedido.contains("Da de alta la webcam")) {
            texto = "{\\\"tareas\\\":[{\\\"categoria\\\":\\\"alta\\\","
                + "\\\"texto\\\":\\\"alta\\\"}]}";
        } else if (pedido.contains("Ficha del rat")) {
            texto = "{\\\"nombre\\\":\\\"Ratón\\\",\\\"precio\\\":9.9}";
        } else if (pedido.contains("Repartes una petici")) {
            texto = "{\\\"tareas\\\":[{\\\"categoria\\\":\\\"consulta\\\","
                + "\\\"texto\\\":\\\"consulta\\\"}]}";
        } else if (pedido.contains("Webcam a 45")
                || pedido.contains("Da de alta la webcam")) {
            texto = "{\\\"nombre\\\":\\\"Webcam\\\",\\\"precio\\\":45.0,"
                + "\\\"iva\\\":\\\"aparte\\\",\\\"unidades\\\":60,"
                + "\\\"garantiaMeses\\\":24}";
        } else if (pedido.contains("citas")) {
            texto = "{\\\"texto\\\":\\\"Falso.\\\",\\\"citas\\\":[]}";
        }
        return mensaje("\"" + texto + "\"", "", "stop");
    }

    static String mensaje(String contenido, String extra, String motivo) {
        return "{\"id\":\"f\",\"object\":\"chat.completion\",\"created\":0,"
            + "\"model\":\"falso\",\"choices\":[{\"index\":0,"
            + "\"finish_reason\":\"" + motivo + "\",\"message\":{\"role\":"
            + "\"assistant\",\"content\":" + contenido + extra + "}}],"
            + "\"usage\":{\"prompt_tokens\":7,\"completion_tokens\":3,"
            + "\"total_tokens\":10}}";
    }
}
