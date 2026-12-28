package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.io.UncheckedIOException;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import com.openai.errors.OpenAIIoException;
import com.openai.errors.RateLimitException;
import com.openai.errors.UnauthorizedException;

@SpringBootTest(properties = {
    "spring.ai.openai.api-key=" + ProveedorFalso.CLAVE,
    "spring.ai.openai.chat.model=" + ProveedorFalso.MODELO,
    "spring.ai.openai.timeout=1s"})
class Cap05Test {

    static final ProveedorFalso proveedor = arrancar();

    static ProveedorFalso arrancar() {
        try {
            return new ProveedorFalso(0, false);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    @DynamicPropertySource
    static void direccionBase(DynamicPropertyRegistry propiedades) {
        propiedades.add("spring.ai.openai.base-url", proveedor::url);
    }

    @AfterAll
    static void parar() {
        proveedor.parar();
    }

    @Autowired
    AsistenteService asistente;

    @Test
    void un429SeReintenta() {
        proveedor.responder("429", "200");

        assertThat(asistente.preguntar("Hola"))
            .isEqualTo(ProveedorFalso.RESPUESTA);
        assertThat(proveedor.respuestas()).containsExactly("429", "200");
    }

    @Test
    void dosReintentosSonTresPeticiones() {
        proveedor.responder("429");

        assertThatThrownBy(() -> asistente.preguntar("Hola"))
            .isInstanceOf(RateLimitException.class);
        assertThat(proveedor.respuestas())
            .containsExactly("429", "429", "429");
    }

    @Test
    void elTiempoAgotadoTambienSeReintenta() {
        proveedor.responder("lento:2");

        assertThatThrownBy(() -> asistente.preguntar("Hola"))
            .isInstanceOf(OpenAIIoException.class);
        assertThat(proveedor.respuestas()).hasSize(3);
    }

    @Test
    void un401NoSeReintenta() {
        proveedor.responder("401");

        assertThatThrownBy(() -> asistente.preguntar("Hola"))
            .isInstanceOf(UnauthorizedException.class);
        assertThat(proveedor.respuestas()).containsExactly("401");
    }
}
