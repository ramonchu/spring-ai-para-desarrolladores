package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.document.Document;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.FilterExpressionBuilder;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.simple.JdbcClient;

import com.ejemplo.catalogo.PostgresDePrueba;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap10Test {

    // Dos fragmentos inventados: el texto completo no necesita sus
    // vectores, pero guardarlos en el almacén sí.
    static final String MANUAL = """
        # Lámpara de prueba

        ## Especificaciones

        La lámpara LM-20 da 400 lúmenes y tiene garantía.""";
    static final String POLITICA = """
        # Política de prueba

        ## Plazo

        Las garantías duran dos años.""";

    @TestConfiguration(proxyBeanMethods = false)
    static class ConEmbeddingsFalsos {

        @Bean
        @Primary
        EmbeddingsFalsos embeddingsFalsos() {
            return new EmbeddingsFalsos(Map.of(
                MANUAL, vector(1, 0), POLITICA, vector(0, 1)));
        }
    }

    @Autowired
    VectorStore almacen;
    @Autowired
    JdbcClient jdbc;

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

    @Test
    void elTextoCompletoReduceLasPalabrasALaRaiz() {
        var recuperador = new RecuperadorTextoCompleto(jdbc, 5);

        // «dura» y «garantía» casan con «duran» y «garantías».
        List<Document> recuperados =
            recuperador.retrieve(new Query("¿Cuánto dura la garantía?"));

        assertThat(recuperados).extracting(d -> d.getMetadata().get("fuente"))
            .containsExactly("politicas/prueba.md", "manuales/7-lampara.md");
        assertThat(recuperados.getFirst().getScore()).isPositive();
    }

    @Test
    void elTextoCompletoAplicaLaExpresionDeFiltro() {
        var recuperador = new RecuperadorTextoCompleto(jdbc, 5);
        var soloLaLampara = Query.builder()
            .text("¿Cuánto dura la garantía?")
            .context(Map.of(VectorStoreDocumentRetriever.FILTER_EXPRESSION,
                new FilterExpressionBuilder().eq("producto_id", 7).build()))
            .build();
        var enTexto = Query.builder()
            .text("¿Cuánto dura la garantía?")
            .context(Map.of(VectorStoreDocumentRetriever.FILTER_EXPRESSION,
                "producto_id == 7"))
            .build();

        assertThat(recuperador.retrieve(soloLaLampara))
            .extracting(d -> d.getMetadata().get("fuente"))
            .containsExactly("manuales/7-lampara.md");
        assertThat(recuperador.retrieve(enTexto))
            .extracting(d -> d.getMetadata().get("fuente"))
            .containsExactly("manuales/7-lampara.md");
    }

    @Test
    void laFusionPremiaLoQueSaleEnLasDosListas() {
        Document a = new Document("a", "A", Map.of());
        Document b = new Document("b", "B", Map.of());
        Document c = new Document("c", "C", Map.of());

        // a: 1/61 + 1/62; c: 1/63 + 1/61; b: 1/62.
        List<Document> fusion = RecuperadorHibrido.fusionar(
            List.of(List.of(a, b, c), List.of(c, a)), 3);

        assertThat(fusion).extracting(Document::getId)
            .containsExactly("a", "c", "b");
    }
}
