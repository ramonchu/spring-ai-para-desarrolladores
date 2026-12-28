import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;

import com.sun.net.httpserver.HttpServer;

/**
 * El proveedor falso del apéndice A (no es código del libro): responde
 * «ok» a cualquier petición, sin modelo, sin red y sin gasto, y escribe
 * cada una como le llega, con su método, su ruta y su cuerpo.
 *
 * Uso: java ProveedorFalso.java <puerto>
 */
public class ProveedorFalso {

    private static final String RESPUESTA = """
            {"id": "falso", "object": "chat.completion", "created": 0,
             "model": "falso",
             "choices": [{"index": 0, "finish_reason": "stop",
               "message": {"role": "assistant", "content": "ok"}}]}""";

    public static void main(String[] args) throws IOException {
        var servidor = HttpServer.create(new InetSocketAddress(
                "127.0.0.1", Integer.parseInt(args[0])), 0);
        servidor.createContext("/", intercambio -> {
            var pedido = new String(
                    intercambio.getRequestBody().readAllBytes(),
                    StandardCharsets.UTF_8);
            System.out.println(intercambio.getRequestMethod() + " "
                    + intercambio.getRequestURI().getPath() + " " + pedido);
            System.out.flush();
            var cuerpo = RESPUESTA.getBytes(StandardCharsets.UTF_8);
            intercambio.getResponseHeaders()
                    .add("Content-Type", "application/json");
            try (intercambio) {
                intercambio.sendResponseHeaders(200, cuerpo.length);
                intercambio.getResponseBody().write(cuerpo);
            }
        });
        servidor.start();
    }
}
