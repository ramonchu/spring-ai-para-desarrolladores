package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.Embedding;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.embedding.EmbeddingRequest;
import org.springframework.ai.embedding.EmbeddingResponse;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.FilterExpressionBuilder;
import org.springframework.ai.vectorstore.filter.FilterExpressionTextParser;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import com.ejemplo.catalogo.PostgresDePrueba;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap08Test {

    // Un manual y una política inventados, en una carpeta temporal.
    static final String MANUAL = """
        # Lámpara de prueba

        ## Instalación

        Se enchufa a la corriente.

        ## Especificaciones

        Da 400 lúmenes.
        """;
    static final String POLITICA = """
        # Política de prueba

        ## Plazo

        Treinta días.
        """;

    @TempDir
    static Path corpus;

    @DynamicPropertySource
    static void carpeta(DynamicPropertyRegistry propiedades) {
        propiedades.add("asistente.documentos.carpeta", corpus::toString);
    }

    /** El mismo vector para cada texto; con fallar, una excepción. */
    static class UnVectorParaTodo implements EmbeddingModel {

        boolean fallar;

        @Override
        public EmbeddingResponse call(EmbeddingRequest request) {
            if (fallar) {
                throw new IllegalStateException("El modelo no responde");
            }
            List<Embedding> resultados = new ArrayList<>();
            for (String texto : request.getInstructions()) {
                resultados.add(new Embedding(vector(1), resultados.size()));
            }
            return new EmbeddingResponse(resultados);
        }

        @Override
        public float[] embed(Document document) {
            return vector(1);
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class ConUnVectorParaTodo {

        @Bean
        @Primary
        UnVectorParaTodo unVectorParaTodo() {
            return new UnVectorParaTodo();
        }
    }

    @Autowired
    Ingesta ingesta;

    @Autowired
    VectorStore almacen;

    @Autowired
    UnVectorParaTodo modelo;

    @BeforeEach
    void corpusDePrueba() throws IOException {
        Files.createDirectories(corpus.resolve("manuales"));
        Files.createDirectories(corpus.resolve("politicas"));
        Files.writeString(corpus.resolve("manuales/7-lampara.md"), MANUAL);
        Files.writeString(corpus.resolve("politicas/prueba.md"), POLITICA);
        Files.writeString(corpus.resolve("politicas/README.md"), "# No");
        modelo.fallar = false;
        almacen.delete(
            "fuente in ['manuales/7-lampara.md', 'politicas/prueba.md']");
    }

    /** Todas las filas del almacén: todas están a distancia 0. */
    List<Document> filas(String filtro) {
        return almacen.similaritySearch(SearchRequest.builder()
            .query("lo que sea")
            .topK(100)
            .similarityThresholdAll()
            .filterExpression(filtro)
            .build());
    }

    static List<String> ids(List<Document> documentos) {
        return documentos.stream().map(Document::getId).toList();
    }

    static List<Object> secciones(List<Document> documentos) {
        return documentos.stream()
            .map(d -> d.getMetadata().get("seccion"))
            .toList();
    }

    @Test
    void unFragmentoPorSeccionConSuFuente() throws IOException {
        List<Document> fragmentos = ingesta.trocear(ingesta.leer());

        assertThat(secciones(fragmentos))
            .containsExactly("Instalación", "Especificaciones", "Plazo");
        assertThat(fragmentos.get(0).getText()).isEqualTo("""
            # Lámpara de prueba

            ## Instalación

            Se enchufa a la corriente.""");
        assertThat(fragmentos.get(0).getMetadata())
            .containsEntry("fuente", "manuales/7-lampara.md")
            .containsEntry("producto_id", 7);
        assertThat(fragmentos.get(2).getMetadata())
            .containsEntry("fuente", "politicas/prueba.md")
            .doesNotContainKey("producto_id");
    }

    @Test
    void dosIngestasSeguidasDejanLasMismasFilas() throws IOException {
        ingesta.ingerir();
        List<String> primera = ids(filas(null));
        ingesta.ingerir();
        List<String> segunda = ids(filas(null));

        assertThat(primera).hasSize(3);
        assertThat(segunda).containsExactlyInAnyOrderElementsOf(primera);
    }

    @Test
    void reingerirBorraLasSeccionesQueYaNoEstan() throws IOException {
        ingesta.ingerir();
        Files.writeString(corpus.resolve("manuales/7-lampara.md"),
            MANUAL.substring(0, MANUAL.indexOf("## Especificaciones")));
        ingesta.ingerir();

        assertThat(secciones(filas(null)))
            .containsExactlyInAnyOrder("Instalación", "Plazo");
    }

    @Test
    void siFallaElModeloNoSeBorraNada() throws IOException {
        ingesta.ingerir();
        modelo.fallar = true;

        assertThatThrownBy(ingesta::ingerir)
            .hasMessageContaining("El modelo no responde");
        modelo.fallar = false;
        assertThat(filas(null)).hasSize(3);
    }

    @Test
    void laExpresionDeFiltroEnTextoEsLaDelBuilder() throws IOException {
        ingesta.ingerir();
        String texto = "fuente == 'politicas/prueba.md'";

        assertThat(new FilterExpressionTextParser().parse(texto)).isEqualTo(
            new FilterExpressionBuilder().eq("fuente", "politicas/prueba.md")
                .build());
        assertThat(secciones(filas(texto))).containsExactly("Plazo");
        assertThat(filas("documento == 'politicas/prueba.md'")).isEmpty();
    }
}
