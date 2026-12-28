package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpStatus;
import org.springframework.test.web.servlet.assertj.MockMvcTester;
import org.springframework.test.web.servlet.assertj.MvcTestResult;
import org.springframework.test.web.servlet.result.MockMvcResultHandlers;

import com.ejemplo.catalogo.PostgresDePrueba;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap09Test {

    // Dos fragmentos inventados: la pregunta está junto al del manual y
    // lejos de la política; la pregunta sin fuente, lejos de los dos.
    static final String MANUAL = """
        # Lámpara de prueba

        ## Especificaciones

        Da 400 lúmenes.""";
    static final String POLITICA = """
        # Política de prueba

        ## Plazo

        Treinta días.""";
    static final String PREGUNTA = "¿Cuántos lúmenes da la lámpara?";
    static final String SIN_FUENTE = "¿A qué hora abre la tienda?";
    static final Map<String, float[]> VECTORES = Map.of(
        MANUAL, vector(1, 0, 0),
        POLITICA, vector(0, 1, 0),
        PREGUNTA, vector(1, 0, 0),
        SIN_FUENTE, vector(0, 0, 1));

    static final String CITA_MANUAL = """
        {"texto": "Da 400 lúmenes.", "citas": [{"fuente":
         "manuales/7-lampara.md", "seccion": "Especificaciones"}]}""";
    static final String CITA_POLITICA = """
        {"texto": "Treinta días.", "citas": [{"fuente":
         "politicas/prueba.md", "seccion": "Plazo"}]}""";
    static final String NO_LO_SE = """
        {"texto": "No lo sé.", "citas": []}""";

    @TestConfiguration(proxyBeanMethods = false)
    static class ConEmbeddingsFalsos {

        @Bean
        @Primary
        EmbeddingsFalsos embeddingsFalsos() {
            return new EmbeddingsFalsos(VECTORES);
        }
    }

    @Autowired
    VectorStore almacen;

    List<Document> fragmentos = List.of(
        new Document(MANUAL, Map.of("fuente", "manuales/7-lampara.md",
            "seccion", "Especificaciones", "producto_id", 7)),
        new Document(POLITICA, Map.of("fuente", "politicas/prueba.md",
            "seccion", "Plazo")));

    @BeforeEach
    void guardar() {
        almacen.add(fragmentos);
    }

    @AfterEach
    void borrar() {
        almacen.delete(fragmentos.stream().map(Document::getId).toList());
    }

    MvcTestResult preguntar(ModeloFalso modelo, String pregunta) {
        var conModeloFalso = new DocumentosService(
            ChatClient.builder(modelo), almacen, 4, 0.80);
        var mvc = MockMvcTester.of(
            List.of(new DocumentosController(conModeloFalso)),
            b -> b.alwaysDo(MockMvcResultHandlers.print()).build());
        return mvc.get().uri("/asistente/documentos")
            .param("pregunta", pregunta)
            .exchange();
    }

    @Test
    void laCitaEsDeUnFragmentoRecuperado() {
        var modelo = new ModeloFalso(CITA_MANUAL);

        assertThat(preguntar(modelo, PREGUNTA)).hasStatusOk()
            .bodyJson().extractingPath("$.citas[0].fuente")
            .isEqualTo("manuales/7-lampara.md");
        String enviado = modelo.ultimoPrompt().getUserMessage().getText();
        assertThat(enviado)
            .contains("Fuente: manuales/7-lampara.md", PREGUNTA)
            .doesNotContain("politicas/prueba.md");
    }

    @Test
    void unaCitaQueNoSeRecuperoLaCazaElCodigo() {
        var modelo = new ModeloFalso(CITA_POLITICA);

        assertThat(preguntar(modelo, PREGUNTA))
            .hasStatus(HttpStatus.BAD_GATEWAY)
            .bodyJson().extractingPath("$.cita.fuente")
            .isEqualTo("politicas/prueba.md");
    }

    @Test
    void sinFragmentosLaPreguntaNoLlegaAlModelo() {
        var modelo = new ModeloFalso(NO_LO_SE);

        assertThat(preguntar(modelo, SIN_FUENTE)).hasStatusOk()
            .bodyJson().extractingPath("$.citas").asArray().isEmpty();
        String enviado = modelo.ultimoPrompt().getUserMessage().getText();
        assertThat(enviado).startsWith("Ningún fragmento")
            .doesNotContain(SIN_FUENTE);
    }
}
