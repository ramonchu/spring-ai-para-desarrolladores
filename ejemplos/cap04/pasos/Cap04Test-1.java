package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.List;

import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.http.HttpStatus;
import org.springframework.test.web.servlet.assertj.MockMvcTester;
import org.springframework.test.web.servlet.assertj.MvcTestResult;
import org.springframework.test.web.servlet.result.MockMvcResultHandlers;

import tools.jackson.core.exc.StreamReadException;
import tools.jackson.databind.json.JsonMapper;

class Cap04Test {

    static final String CORREO = "Webcam Full HD 1080p a 45 €, IVA aparte.";
    static final String FICHA = """
        {"nombre": "Webcam Full HD 1080p", "precio": 45.0,
         "iva": "aparte", "unidades": 60, "garantiaMeses": 24}""";

    static MvcTestResult extraer(ModeloFalso modelo) {
        var fichas = new FichasService(ChatClient.builder(modelo));
        var mvc = MockMvcTester.of(List.of(new FichasController(fichas)),
            b -> b.alwaysDo(MockMvcResultHandlers.print()).build());
        return mvc.post().uri("/asistente/fichas")
            .contentType("text/plain;charset=UTF-8")
            .content(CORREO)
            .exchange();
    }

    @Test
    void entityLimpiaElBloqueDeCodigo() {
        String bloque = "```json\n" + FICHA + "\n```";
        var modelo = new ModeloFalso(bloque);

        assertThatThrownBy(() -> JsonMapper.shared()
                .readValue(bloque, FichaProducto.class))
            .isInstanceOf(StreamReadException.class);
        assertThat(extraer(modelo)).hasStatusOk()
            .bodyJson().extractingPath("$.iva").isEqualTo("aparte");
        assertThat(modelo.llamadas()).isEqualTo(1);
    }

    @Test
    void unPrecioConMonedaNoEsUnaFicha() {
        var modelo = new ModeloFalso(
            FICHA.replace("45.0", "\"89,90 €\""));

        assertThat(extraer(modelo)).hasStatus(HttpStatus.BAD_GATEWAY)
            .bodyJson().extractingPath("$.detail").asString()
            .contains("89,90 €");
        assertThat(modelo.llamadas()).isEqualTo(1);
    }
}
