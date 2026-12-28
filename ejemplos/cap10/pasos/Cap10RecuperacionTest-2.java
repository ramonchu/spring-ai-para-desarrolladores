package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Path;
import java.util.List;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.TestInstance;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.ai.document.Document;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.retrieval.search.DocumentRetriever;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;

import com.ejemplo.catalogo.PostgresDePrueba;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * La medida de la recuperación con las treinta preguntas de
 * preguntas.json: en qué puesto sale el primer fragmento con la frase de
 * cada una. Llama al modelo de embeddings: solo corre con
 * -Dgroups=modelo.
 */
@SpringBootTest
@Import(PostgresDePrueba.class)
@Tag("modelo")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class Cap10RecuperacionTest {

    static final int TOP_K = 5;
    static final int CANDIDATOS = 2 * TOP_K;

    record Pregunta(String pregunta, String documento, String seccion,
            String frase) {

        @Override
        public String toString() {
            return pregunta;
        }
    }

    @Value("${asistente.documentos.carpeta}")
    String carpeta;
    @Autowired
    Ingesta ingesta;
    @Autowired
    VectorStore almacen;
    @Autowired
    JdbcClient jdbc;

    List<Pregunta> preguntas;
    InformeRecuperacion informe;
    DocumentRetriever vectores;
    DocumentRetriever texto;
    DocumentRetriever hibrido;

    /** Las preguntas, de preguntas.json: con PER_CLASS, sin static. */
    List<Pregunta> preguntas() throws IOException {
        if (preguntas == null) {
            preguntas = JsonMapper.shared().readValue(
                Path.of(carpeta, "preguntas.json").toFile(),
                new TypeReference<List<Pregunta>>() { });
        }
        return preguntas;
    }

    @BeforeAll
    void preparar() throws IOException {
        ingesta.ingerir();
        informe = new InformeRecuperacion(
            preguntas().stream().map(Pregunta::pregunta).toList(), TOP_K);

        informe.columna("vectores", "VectorStoreDocumentRetriever, sin"
            + " umbral;\ncada búsqueda, una petición al modelo de"
            + " embeddings");
        vectores = VectorStoreDocumentRetriever.builder()
            .vectorStore(almacen)
            .topK(TOP_K)
            .build();

        informe.columna("texto", "RecuperadorTextoCompleto, sin modelo");
        texto = new RecuperadorTextoCompleto(jdbc, TOP_K);

        informe.columna("híbrida", "RecuperadorHibrido: RRF de "
            + CANDIDATOS + " candidatos por vectores\ny " + CANDIDATOS
            + " por texto completo");
        hibrido = RecuperadorHibrido.vectoresYTextoCompleto(almacen, jdbc,
            CANDIDATOS, TOP_K);
    }

    @ParameterizedTest
    @MethodSource("preguntas")
    void soloVectores(Pregunta p) throws IOException {
        medir("vectores", p, vectores, new Query(p.pregunta()));
    }

    @ParameterizedTest
    @MethodSource("preguntas")
    void soloTextoCompleto(Pregunta p) throws IOException {
        medir("texto", p, texto, new Query(p.pregunta()));
    }

    @ParameterizedTest
    @MethodSource("preguntas")
    void busquedaHibrida(Pregunta p) throws IOException {
        medir("híbrida", p, hibrido, new Query(p.pregunta()));
    }

    void medir(String columna, Pregunta p, DocumentRetriever recuperador,
            Query consulta) throws IOException {
        informe.contar(columna, "búsquedas");
        anotar(columna, p, recuperador.retrieve(consulta));
    }

    /** Comprueba la forma de lo recuperado y anota el puesto de la frase. */
    void anotar(String columna, Pregunta p, List<Document> recuperados)
            throws IOException {
        assertThat(recuperados).hasSizeLessThanOrEqualTo(TOP_K)
            .allSatisfy(f ->
                assertThat(f.getMetadata()).containsKey("fuente"));
        informe.anotar(columna, numero(p),
            InformeRecuperacion.puesto(recuperados, p.frase()));
    }

    int numero(Pregunta p) throws IOException {
        return preguntas().indexOf(p) + 1;
    }

    @AfterAll
    void guardar() throws IOException {
        informe.guardar(Path.of("target", "medida-recuperacion.txt"));
    }
}
