package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.stream.Stream;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.mcp.annotation.McpResource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Los cinco manuales de ejemplos/documentos/manuales, publicados por el
 * servidor MCP como recursos: manual://catalogo/raton es el del ratón.
 */
@Component
public class ManualesCatalogo {

    static final List<String> PRODUCTOS =
        List.of("teclado", "monitor", "raton", "auriculares", "cable-hdmi");

    private static final Logger log =
        LoggerFactory.getLogger(ManualesCatalogo.class);

    private final Path manuales;

    public ManualesCatalogo(
            @Value("${asistente.documentos.carpeta}") String carpeta) {
        this.manuales = Path.of(carpeta, "manuales");
    }

    @McpResource(uri = "manual://catalogo/{producto}", name = "manual",
        description = "El manual de un producto de catalogo, en Markdown."
            + " producto es teclado, monitor, raton, auriculares o"
            + " cable-hdmi.",
        mimeType = "text/markdown")
    public String manual(String producto) {
        log.info("Recurso manual, producto «{}»", producto);
        if (!PRODUCTOS.contains(producto)) {
            throw new NoSuchElementException("No hay manual de «" + producto
                + "»: los hay de " + String.join(", ", PRODUCTOS));
        }
        try (Stream<Path> ficheros = Files.list(manuales)) {
            Path fichero = ficheros
                .filter(f -> f.getFileName().toString()
                    .matches("\\d+-" + producto + "\\.md"))
                .findFirst().orElseThrow();
            return Files.readString(fichero);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
