package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SafeGuardAdvisor;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.client.advisor.StructuredOutputValidationAdvisor;
import org.springframework.ai.chat.client.advisor.ToolCallingAdvisor;
import org.springframework.ai.chat.client.advisor.api.Advisor;
import org.springframework.ai.chat.client.advisor.vectorstore.QuestionAnswerAdvisor;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.mcp.SyncMcpToolCallbackProvider;
import org.springframework.ai.rag.Query;
import org.springframework.ai.rag.advisor.RetrievalAugmentationAdvisor;
import org.springframework.ai.rag.preretrieval.query.transformation.QueryTransformer;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.session.advisor.SessionAdvisors;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.ApplicationContext;
import org.springframework.context.annotation.Import;
import org.springframework.core.Ordered;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.ejemplo.catalogo.ProductoRepository;
import com.sun.net.httpserver.HttpServer;

import jakarta.validation.Validator;

/**
 * Ejecuta cada fragmento de Java de la chuleta sobre catalogo tal como lo
 * deja el capítulo 19, con PostgreSQL en Testcontainers y el proveedor
 * falso de Proveedor.java, y escribe lo que devuelve cada uno y el orden
 * de cada advisor.
 */
@SpringBootTest
@Import(PostgresDePrueba.class)
class ChuletaTest {

    static final HttpServer PROVEEDOR;

    static {
        try {
            PROVEEDOR = (HttpServer) Class.forName("Proveedor")
                .getMethod("arrancar", String.class, int.class)
                .invoke(null, "127.0.0.1", 0);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private static final Map<String, String> ANOTADO = new LinkedHashMap<>();

    static void anota(String clave, String valor) {
        ANOTADO.put(clave, valor);
    }

    @DynamicPropertySource
    static void proveedor(DynamicPropertyRegistry registro) {
        registro.add("spring.ai.openai.base-url", () -> "http://127.0.0.1:"
            + PROVEEDOR.getAddress().getPort() + "/v1");
        registro.add("spring.ai.openai.api-key", () -> "clave-falsa");
        registro.add("spring.ai.openai.chat.model", () -> "modelo-de-prueba");
        registro.add("spring.ai.openai.embedding.model", () -> "falso");
        registro.add("asistente.modelo.peticiones-por-minuto", () -> "0");
    }

    @Autowired
    ApplicationContext contexto;
    @Autowired
    VectorStore almacen;
    @Autowired
    EmbeddingModel embeddings;
    @Autowired
    SessionService sesiones;
    @Autowired
    ProductoRepository productos;
    @Autowired
    Validator validator;
    @Autowired
    RegistroSalidasAdvisor registro;

    Chuleta chuleta;

    @BeforeEach
    void preparar() {
        chuleta = new Chuleta();
        chuleta.builder = contexto.getBean(ChatClient.Builder.class);
        chuleta.chat = contexto.getBean(ChatClient.Builder.class).build();
        chuleta.almacen = almacen;
        chuleta.embeddings = embeddings;
        chuleta.sesiones = sesiones;
        chuleta.productos = productos;
        chuleta.validator = validator;
        chuleta.mcp = SyncMcpToolCallbackProvider.builder()
            .mcpClients(List.of()).build();
    }

    @Test
    void cliente() {
        chuleta.cliente();
        chuleta.llamadas();
    }

    @Test
    void advisors() {
        chuleta.advisors();
        assertThat(chuleta.conRegistro(registro)).isNotNull();
        var aviso = new AvisoAdvisor();
        ChatClient.builder(new ModeloFalso("sin red")).defaultAdvisors(aviso)
            .build().prompt().user("Hola").call().content();
    }

    @Test
    void estructurada() {
        chuleta.salidaEstructurada();
    }

    /**
     * El validador, pasado con advisors(...), repite la llamada: con una
     * respuesta que no es JSON, maxRepeatAttempts(2) da tres llamadas.
     */
    @Test
    void repeticiones() {
        var modelo = new ModeloFalso("no es JSON");
        var validador = StructuredOutputValidationAdvisor.builder()
            .outputType(Chuleta.Ficha.class)
            .maxRepeatAttempts(2)
            .build();
        var llamada = ChatClient.builder(modelo).build()
            .prompt().user("Ficha del ratón: 9,90 €")
            .advisors(validador)
            .call();
        // Sin JSON no hay Ficha que devolver.
        assertThatThrownBy(() -> llamada.entity(Chuleta.Ficha.class))
            .isInstanceOf(RuntimeException.class);
        anota("llamadas con el validador", String.valueOf(modelo.llamadas()));
        assertThat(modelo.llamadas()).isEqualTo(3);
    }

    @Test
    void documentos() {
        chuleta.documentos();
        chuleta.trocear(List.of(new Document("La pila dura 12 meses.")));
        almacen.add(List.of(new Document("La pila dura 12 meses.",
            Map.of("fuente", "manuales/3-raton.md", "seccion",
                "Especificaciones", "producto_id", 3))));
        chuleta.rag();
        var reescritura = (QueryTransformer) chuleta.reescritura();
        anota("reescrita", reescritura.transform(Query.builder()
            .text("¿Y la garantía?")
            .history(new UserMessage("El ratón"), new AssistantMessage("Sí."))
            .build()).text());
    }

    @Test
    void herramientas() {
        chuleta.herramientas();
        chuleta.clienteMcp();
        assertThat(chuleta.listarProductos()).hasSize(5);
        assertThat(chuleta.manual("raton")).isEqualTo("# raton");
    }

    /** «HIGHEST + 300», «0», «LOWEST - 900»: como en la tabla. */
    static String legible(int orden) {
        if (orden == Ordered.HIGHEST_PRECEDENCE) {
            return "HIGHEST";
        }
        if (orden < Integer.MIN_VALUE / 2) {
            return "HIGHEST + " + (orden - Ordered.HIGHEST_PRECEDENCE);
        }
        if (orden > Integer.MAX_VALUE / 2) {
            return "LOWEST - " + (Ordered.LOWEST_PRECEDENCE - orden);
        }
        return String.valueOf(orden);
    }

    @Test
    void ordenes() {
        var recuperador = VectorStoreDocumentRetriever.builder()
            .vectorStore(almacen).build();
        List<Advisor> todos = new ArrayList<>();
        todos.add(new TextoDelJuez());
        todos.add(new EnmascararDatosAdvisor());
        Object sesion = SessionAdvisors.builder(sesiones).build();
        if (sesion instanceof List<?> lista) {
            lista.forEach(a -> todos.add((Advisor) a));
        } else {
            todos.addAll(List.of((Advisor[]) sesion));
        }
        todos.add(ToolCallingAdvisor.builder().build());
        todos.add(new LlamadasAdvisor());
        todos.add(new SimpleLoggerAdvisor());
        todos.add(QuestionAnswerAdvisor.builder(almacen).build());
        todos.add(RetrievalAugmentationAdvisor.builder()
            .documentRetriever(recuperador).build());
        // Como en Cap17Test: detrás del RAG.
        todos.add(SafeGuardAdvisor.builder()
            .sensitiveWords(List.of("da de alta")).order(1).build());
        todos.add(StructuredOutputValidationAdvisor.builder()
            .outputType(Chuleta.Ficha.class).build());
        todos.add(registro);
        todos.add(new CuentaAdvisor());
        todos.add(new LimitePorMinuto(1));
        for (Advisor a : todos) {
            anota("orden " + a.getClass().getSimpleName(),
                legible(a.getOrder()));
        }
    }

    @AfterAll
    static void escribir() {
        ANOTADO.forEach((clave, valor) ->
            System.out.println("CHULETA " + clave + " = " + valor));
        PROVEEDOR.stop(0);
    }
}
