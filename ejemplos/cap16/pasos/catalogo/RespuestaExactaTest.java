package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;

/**
 * Lo que no se hace: comparar el texto exacto de una respuesta. La primera
 * ejecución guarda la respuesta en src/test/resources y pasa; las
 * siguientes la comparan, letra a letra, con la que dé el modelo.
 */
@SpringBootTest
@Import(PostgresDePrueba.class)
@Tag("modelo")
class RespuestaExactaTest {

    static final String PREGUNTA =
        "¿Qué tengo que hacer para devolver un producto?";
    static final Path ESPERADA =
        Path.of("src", "test", "resources", "respuesta-esperada.txt");

    @Autowired
    Ingesta ingesta;
    @Autowired
    DocumentosService documentos;

    @Test
    void daLaMismaRespuestaQueLaVezAnterior() throws IOException {
        ingesta.ingerir();
        String texto = documentos.responder(PREGUNTA, null).texto();
        if (Files.notExists(ESPERADA)) {
            Files.createDirectories(ESPERADA.getParent());
            Files.writeString(ESPERADA, texto);
            System.out.println("Guardada en " + ESPERADA + ": " + texto);
        }
        assertThat(texto).isEqualTo(Files.readString(ESPERADA));
    }
}
