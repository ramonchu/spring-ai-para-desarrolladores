package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.List;

import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.test.web.servlet.assertj.MockMvcTester;
import org.springframework.test.web.servlet.assertj.MvcTestResult;
import org.springframework.test.web.servlet.result.MockMvcResultHandlers;

import com.ejemplo.catalogo.PostgresDePrueba;

import jakarta.validation.Validator;
import tools.jackson.core.exc.StreamReadException;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap04Test {

    static final String CORREO = "Webcam Full HD 1080p a 45 €, IVA aparte.";
    static final String FICHA = """
        {"nombre": "Webcam Full HD 1080p", "precio": 45.0,
         "iva": "aparte", "unidades": 60, "garantiaMeses": 24}""";

    @Autowired
    Validator validator;

    @Autowired
    FichasService fichas;

    MvcTestResult extraer(ModeloFalso modelo) {
        var conModeloFalso =
            new FichasService(ChatClient.builder(modelo), validator);
        var mvc = MockMvcTester.of(
            List.of(new FichasController(conModeloFalso)),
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
        assertThat(modelo.llamadas()).isEqualTo(3);
    }

    @Test
    void unPrecioConMonedaNoEsUnaFicha() {
        var modelo = new ModeloFalso(
            FICHA.replace("45.0", "\"89,90 €\""));

        assertThat(extraer(modelo)).hasStatus(HttpStatus.BAD_GATEWAY)
            .bodyJson().extractingPath("$.detail").asString()
            .contains("89,90 €");
        assertThat(modelo.llamadas()).isEqualTo(3);
    }

    @Test
    void unJsonCortadoNoEsUnaFicha() {
        var modelo = new ModeloFalso(FICHA.substring(0, 60));

        assertThat(extraer(modelo)).hasStatus(HttpStatus.BAD_GATEWAY);
        assertThat(modelo.llamadas()).isEqualTo(3);
    }

    @Test
    void unaGarantiaNegativaLaParaBeanValidation() {
        var modelo = new ModeloFalso(FICHA.replace("24", "-12"));

        assertThat(extraer(modelo))
            .hasStatus(HttpStatus.UNPROCESSABLE_CONTENT)
            .bodyJson().extractingPath("$.errores[0]").asString()
            .startsWith("garantiaMeses: ");
        assertThat(modelo.llamadas()).isEqualTo(1);
    }

    @Test
    @Tag("modelo")
    void elModeloDevuelveUnaFichaValida() {
        FichaProducto ficha = fichas.extraer("""
        De: Jorge Pons <jorge.pons@llevant-distribuciones.example>
        Para: Lucía Ferrer <compras@tienda.example>
        Asunto: Oferta webcam

        Hola, Lucía:

        Como hablamos el martes, te paso la oferta de la Webcam Full HD 1080p.
        El precio es de 45 € la unidad, IVA aparte, y tenemos 60 unidades en
        almacén para envío inmediato. La garantía es de dos años.

        Si te encaja, me dices y os la reservo.

        Un saludo,
        Jorge Pons
        Distribuciones Llevant""");

        assertThat(ficha.nombre()).isNotBlank();
    }
}
