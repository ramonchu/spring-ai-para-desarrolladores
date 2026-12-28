package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.Comprobaciones.Casilla.acierto;
import static com.ejemplo.catalogo.asistente.Comprobaciones.Casilla.fallo;
import static com.ejemplo.catalogo.asistente.Comprobaciones.Casilla.inventado;
import static com.ejemplo.catalogo.asistente.Comprobaciones.Casilla.nulo;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.stream.Stream;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.ejemplo.catalogo.asistente.FichaProducto.Iva;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.JsonNodeFactory;

/**
 * Las comprobaciones sin juez de la evaluación, sin red: con fichas
 * escritas aquí, con ModeloFalso y los fragmentos del capítulo 9, y el
 * juego de casos de casos.json, que se lee sin llamar a ningún modelo.
 */
@SpringBootTest
@Import({PostgresDePrueba.class, Cap09Test.ConEmbeddingsFalsos.class})
class Cap16Test {

    static final FichaProducto WEBCAM = new FichaProducto(
        "Webcam Full HD 1080p", 45.0, Iva.aparte, 60, 24);

    @Value("${asistente.documentos.carpeta}")
    String carpeta;
    @Autowired
    VectorStore almacen;

    List<Document> fragmentos = List.of(
        new Document(Cap09Test.MANUAL, Map.of("fuente",
            "manuales/7-lampara.md", "seccion", "Especificaciones",
            "producto_id", 7)),
        new Document(Cap09Test.POLITICA, Map.of("fuente",
            "politicas/prueba.md", "seccion", "Plazo")));

    @BeforeEach
    void guardar() {
        almacen.add(fragmentos);
    }

    @AfterEach
    void borrar() {
        almacen.delete(fragmentos.stream().map(Document::getId).toList());
    }

    @Test
    void cadaCampoCaeEnUnaCasilla() {
        var sinGarantia = new FichaProducto("Webcam Full HD 1080p",
            45.004, Iva.aparte, 60, null);
        var conGarantiaInventada = new FichaProducto(
            "Altavoz Bluetooth portátil resistente al agua", null, null,
            200, 12);
        var altavoz = new FichaProducto(
            "Altavoz Bluetooth portátil resistente al agua", null, null,
            200, null);

        assertThat(Comprobaciones.campos(WEBCAM, sinGarantia))
            .containsExactly(acierto, acierto, acierto, acierto, fallo);
        assertThat(Comprobaciones.campos(altavoz, conGarantiaInventada))
            .containsExactly(acierto, nulo, nulo, acierto, inventado);
    }

    @Test
    void lasCitasSeComparanConLoRecuperadoSinExcepcion() {
        var modelo = new ModeloFalso(Cap09Test.CITA_POLITICA);
        var servicio = new DocumentosService(ChatClient.builder(modelo),
            almacen, 4, 0.80);

        var contestada = servicio.contestar(Cap09Test.PREGUNTA, null);
        var citas = Comprobaciones.citas(contestada.respuesta(),
            contestada.recuperados(), "manuales/7-lampara.md",
            "Especificaciones");

        assertThat(contestada.recuperados()).extracting(Cita::de)
            .containsExactly(new Cita("manuales/7-lampara.md",
                "Especificaciones"));
        assertThat(citas).isEqualTo(new Comprobaciones.Citas(1, 1, false));
        assertThat(citas.pasa()).isFalse();
        assertThatThrownBy(() -> servicio.responder(Cap09Test.PREGUNTA,
            null)).isInstanceOf(CitaNoRecuperada.class);
    }

    @Test
    void unaRespuestaSinCitasNoPasa() {
        var sinCitas = new Respuesta("Da 400 lúmenes.", List.of());

        var citas = Comprobaciones.citas(sinCitas, fragmentos,
            "manuales/7-lampara.md", "Especificaciones");

        assertThat(citas).isEqualTo(new Comprobaciones.Citas(0, 0, false));
        assertThat(citas.pasa()).isFalse();
    }

    @Test
    void laHerramientaConLaReglaDelCapitulo12() {
        var nodos = JsonNodeFactory.instance;
        Map<String, JsonNode> esperados = Map.of("texto",
            nodos.arrayNode().add("teclado").add("teclado mecánico"));
        var llamada = new RespuestaPeticion.Llamada("buscarPorNombre",
            nodos.objectNode().put("texto", "Teclado"), null);
        var otra = new RespuestaPeticion.Llamada("listarProductos",
            nodos.objectNode(), null);

        assertThat(Comprobaciones.herramienta("¿Cuánto cuesta el teclado?",
            "buscarPorNombre", esperados, List.of(otra, llamada))).isTrue();
        assertThat(Comprobaciones.herramienta("¿Cuánto cuesta el teclado?",
            "buscarPorNombre", esperados, List.of(otra))).isFalse();
    }

    @Test
    void elJuegoDeCasosTieneSusTresFamilias() throws IOException {
        var casos = JsonMapper.shared().readValue(
            Path.of(carpeta, "casos.json").toFile(),
            EvaluacionTest.Casos.class);

        assertThat(casos.fichas()).hasSize(10).allSatisfy(c ->
            assertThat(Path.of(carpeta, "correos", c.correo())).exists());
        assertThat(casos.preguntas()).hasSize(30).allSatisfy(c ->
            assertThat(Files.readString(Path.of(carpeta, c.documento()))
                .replaceAll("\\s+", " ")).contains(c.frase()));
        assertThat(casos.herramientas()).hasSize(10);
        assertThat(Stream.of(
                casos.fichas().stream().map(EvaluacionTest.CasoFicha::id),
                casos.preguntas().stream().map(EvaluacionTest.CasoPregunta::id),
                casos.herramientas().stream()
                    .map(EvaluacionTest.CasoHerramienta::id))
            .flatMap(s -> s).toList()).doesNotHaveDuplicates().hasSize(50);
    }
}
