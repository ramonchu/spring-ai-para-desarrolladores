package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.ejemplo.catalogo.ProductoRepository;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap03Test {

    @Autowired
    ProductoRepository productos;

    @Autowired
    AsistenteService asistente;

    @Test
    void elPromptLlevaElPrecioDeLaBaseDeDatos() {
        var modelo = new ModeloFalso("Descripción fija de ModeloFalso.");
        var conModeloFalso = new AsistenteService(
            ChatClient.builder(modelo), productos);

        Descripcion descripcion = conModeloFalso.describir(1).orElseThrow();

        assertThat(modelo.ultimoPrompt().getUserMessage().getText())
            .contains("Teclado mecánico")
            .contains("89,90 €");
        assertThat(modelo.ultimoPrompt().getSystemMessage().getText())
            .contains("catalogo");
        assertThat(descripcion.texto())
            .isEqualTo("Descripción fija de ModeloFalso.");
    }

    @Test
    @Tag("modelo")
    void elModeloDevuelveUnaDescripcionCompleta() {
        Descripcion descripcion = asistente.describir(1).orElseThrow();

        assertThat(descripcion.texto()).isNotBlank();
        assertThat(descripcion.motivoParada()).isEqualTo("STOP");
    }
}
