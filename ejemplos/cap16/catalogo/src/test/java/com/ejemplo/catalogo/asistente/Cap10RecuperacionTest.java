package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.TestInstance;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.preretrieval.query.expansion.MultiQueryExpander;
import org.springframework.ai.rag.preretrieval.query.transformation.RewriteQueryTransformer;
import org.springframework.ai.rag.retrieval.join.ConcatenationDocumentJoiner;
import org.springframework.ai.rag.retrieval.search.DocumentRetriever;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.transformer.splitter.TokenTextSplitter;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.pgvector.PgVectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.simple.JdbcClient;

import com.ejemplo.catalogo.PostgresDePrueba;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * La medida de la recuperación con las treinta preguntas de
 * preguntas.json: en qué puesto sale el primer fragmento con la frase de
 * cada una. Llama al modelo de embeddings, y la reescritura y la
 * expansión, al de chat: solo corre con -Dgroups=modelo.
 */
@SpringBootTest
@Import(PostgresDePrueba.class)
@Tag("modelo")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class Cap10RecuperacionTest {

    static final int TOP_K = 5;
    static final int CANDIDATOS = 2 * TOP_K;
    static final int TOKENS = 130;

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
    @Autowired
    JdbcTemplate jdbcTemplate;
    @Autowired
    EmbeddingModel modelo;
    @Autowired
    ChatClient.Builder chat;

    List<Pregunta> preguntas;
    InformeRecuperacion informe;
    DocumentRetriever vectores;
    DocumentRetriever texto;
    DocumentRetriever hibrido;
    RewriteQueryTransformer reescritura;
    MultiQueryExpander expansion;
    DocumentRetriever porTokens;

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

        informe.columna("reescritura", "RewriteQueryTransformer y la"
            + " búsqueda híbrida\ncon la pregunta reescrita");
        reescritura = RewriteQueryTransformer.builder()
            .chatClientBuilder(chat)
            .build();

        informe.columna("expansión", "MultiQueryExpander, la búsqueda"
            + " híbrida de cada consulta\ny ConcatenationDocumentJoiner; se"
            + " miden los " + TOP_K + " primeros de lo que junta");
        expansion = MultiQueryExpander.builder()
            .chatClientBuilder(chat)
            .build();

        // Los documentos enteros, troceados solo por TokenTextSplitter, en
        // otra tabla que crea PgVectorStore.
        List<Document> fragmentos = TokenTextSplitter.builder()
            .withChunkSize(TOKENS)
            .build()
            .apply(ingesta.leer());
        PgVectorStore otraTabla = PgVectorStore.builder(jdbcTemplate, modelo)
            .vectorTableName("fragmentos_por_tokens")
            .dimensions(1024)
            .initializeSchema(true)
            .build();
        otraTabla.afterPropertiesSet();
        otraTabla.add(fragmentos);
        informe.columna("tokens", "los vectores sobre los documentos"
            + " troceados solo por TokenTextSplitter,\n" + TOKENS
            + " tokens de jtokkit, sin secciones: " + fragmentos.size()
            + " fragmentos");
        porTokens = VectorStoreDocumentRetriever.builder()
            .vectorStore(otraTabla)
            .topK(TOP_K)
            .build();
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

    @ParameterizedTest
    @MethodSource("preguntas")
    void conReescritura(Pregunta p) throws IOException {
        Query reescrita = reescritura.transform(new Query(p.pregunta()));
        informe.contar("reescritura", "llamadas al modelo de chat");
        informe.nota(numero(p), "reescrita: " + reescrita.text());
        medir("reescritura", p, hibrido, reescrita);
    }

    @ParameterizedTest
    @MethodSource("preguntas")
    void conExpansion(Pregunta p) throws IOException {
        List<Query> consultas = expansion.expand(new Query(p.pregunta()));
        informe.contar("expansión", "llamadas al modelo de chat");
        informe.nota(numero(p), "expandida en " + consultas.size() + ":\n"
            + consultas.stream().map(c -> "  " + c.text())
                .collect(Collectors.joining("\n")));
        Map<Query, List<List<Document>>> porConsulta = new LinkedHashMap<>();
        for (Query consulta : consultas) {
            informe.contar("expansión", "búsquedas híbridas");
            porConsulta.put(consulta, List.of(hibrido.retrieve(consulta)));
        }
        List<Document> juntos = new ConcatenationDocumentJoiner()
            .join(porConsulta);
        informe.sumar("expansión", "fragmentos juntados", juntos.size());
        anotar("expansión", p,
            juntos.subList(0, Math.min(TOP_K, juntos.size())));
    }

    @ParameterizedTest
    @MethodSource("preguntas")
    void troceoPorTokens(Pregunta p) throws IOException {
        medir("tokens", p, porTokens, new Query(p.pregunta()));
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
