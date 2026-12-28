package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.ejemplo.catalogo.ProductoRepository;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap07Test {

    static final String PREGUNTA = "algo para escribir";

    // Inventados: cada producto en su propia dirección, y la pregunta
    // más cerca del teclado, después de los auriculares, y así hasta
    // el cable, en el orden de la búsqueda real del capítulo.
    static final Map<String, float[]> VECTORES = Map.of(
        "Teclado mecánico", vector(1, 0, 0, 0, 0),
        "Monitor 27 pulgadas", vector(0, 1, 0, 0, 0),
        "Ratón inalámbrico", vector(0, 0, 1, 0, 0),
        "Auriculares con micrófono", vector(0, 0, 0, 1, 0),
        "Cable HDMI", vector(0, 0, 0, 0, 1),
        PREGUNTA, vector(0.8f, 0.1f, 0.3f, 0.5f, 0.05f));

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

    @Autowired
    ProductoRepository productos;

    @Autowired
    EmbeddingsFalsos modelo;

    List<Document> guardados = List.of();

    ProductosVectorizados vectorizados(int topK, double umbral) {
        return new ProductosVectorizados(almacen, productos, topK, umbral);
    }

    @AfterEach
    void borrar() {
        if (!guardados.isEmpty()) {
            almacen.delete(guardados.stream().map(Document::getId).toList());
        }
    }

    static List<Object> productoIds(List<Document> documentos) {
        return documentos.stream()
            .map(d -> d.getMetadata().get("producto_id"))
            .toList();
    }

    @Test
    void unDocumentPorProductoConSusMetadatos() {
        guardados = vectorizados(5, 0).guardar();

        assertThat(guardados).hasSize(5);
        assertThat(modelo.textos()).contains("Teclado mecánico",
            "Cable HDMI");
        assertThat(guardados.get(0).getMetadata())
            .containsEntry("producto_id", 1L)
            .containsEntry("nombre", "Teclado mecánico")
            .containsEntry("precio", 89.9);
    }

    @Test
    void laBusquedaOrdenaPorDistanciaCoseno() {
        guardados = vectorizados(5, 0).guardar();

        List<Document> encontrados = vectorizados(5, 0).buscar(PREGUNTA);

        assertThat(productoIds(encontrados)).containsExactly(1, 4, 3, 2, 5);
        double esperada = Distancias.coseno(VECTORES.get(PREGUNTA),
            VECTORES.get("Teclado mecánico"));
        assertThat((Float) encontrados.get(0).getMetadata().get("distance"))
            .isCloseTo((float) esperada, within(1e-5f));
        assertThat(encontrados.get(0).getScore())
            .isCloseTo(1 - esperada, within(1e-5));
    }

    @Test
    void topKYUmbralDeSimilitudRecortanLaBusqueda() {
        guardados = vectorizados(5, 0).guardar();

        assertThat(productoIds(vectorizados(2, 0).buscar(PREGUNTA)))
            .containsExactly(1, 4);
        assertThat(productoIds(vectorizados(5, 0.8).buscar(PREGUNTA)))
            .containsExactly(1);
    }
}
