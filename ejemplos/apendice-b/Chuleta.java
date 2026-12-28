package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.ChuletaTest.*;

import java.util.List;
import java.util.Map;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.ChatClientBuilderCustomizer;
import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.ResponseEntity;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.client.advisor.StructuredOutputValidationAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.ai.chat.client.advisor.vectorstore.QuestionAnswerAdvisor;
import org.springframework.ai.chat.metadata.Usage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.chat.prompt.PromptTemplate;
import org.springframework.ai.document.Document;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.ai.mcp.SyncMcpToolCallbackProvider;
import org.springframework.ai.mcp.annotation.McpResource;
import org.springframework.ai.mcp.annotation.McpTool;
import org.springframework.ai.mcp.annotation.McpTool.McpAnnotations;
import org.springframework.ai.model.tool.ToolCallDecisions;
import org.springframework.ai.model.tool.ToolCallLimitExceededException;
import org.springframework.ai.rag.advisor.RetrievalAugmentationAdvisor;
import org.springframework.ai.rag.generation.augmentation.ContextualQueryAugmenter;
import org.springframework.ai.rag.preretrieval.query.transformation.CompressionQueryTransformer;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.session.EventFilter;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.session.advisor.SessionAdvisors;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.ai.transformer.splitter.TokenTextSplitter;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.FilterExpressionBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.core.Ordered;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.Validator;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Positive;
import reactor.core.publisher.Flux;

/**
 * Los fragmentos de Java del apéndice B, tal como están impresos: cada
 * párrafo de cada bloque del apéndice aparece aquí seguido (lo comprueba
 * comprobar.py), y ChuletaTest ejecuta cada método contra un proveedor
 * falso. No es código de catalogo.
 */
class Chuleta {

    private static final Logger log = LoggerFactory.getLogger(Chuleta.class);

    static final Resource RESPONDER_CON_CITAS =
        new ClassPathResource("prompts/responder-con-citas.st");
    static final Resource SIN_FUENTE =
        new ClassPathResource("prompts/sin-fuente.st");
    static final Resource REESCRIBIR =
        new ClassPathResource("prompts/reescribir-pregunta.st");

    ChatClient.Builder builder;
    ChatClient chat;
    VectorStore almacen;
    EmbeddingModel embeddings;
    SessionService sesiones;
    ProductoRepository productos;
    Validator validator;
    SyncMcpToolCallbackProvider mcp;
    Object herramientas = this;

    void cliente() {
        ChatClient chat = builder
            .defaultSystem(new ClassPathResource("prompts/sistema.st"))
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
        this.chat = chat;
    }

    void llamadas() {
        // Texto entra, texto sale (cap. 3)
        String texto = chat.prompt()
            .user("¿Cuánto cuesta el teclado mecánico?")
            .call()
            .content();

        // Plantilla con huecos y opciones de esta llamada (cap. 3)
        ChatResponse respuesta = chat.prompt()
            .user(u -> u.text("Describe en una frase {nombre}.")
                .param("nombre", "un teclado mecánico"))
            .options(ChatOptions.builder().maxTokens(2000))
            .call()
            .chatResponse();

        // Lo que trae la respuesta además del texto (caps. 3 y 4)
        String contenido = respuesta.getResult().getOutput().getText();
        String motivo = respuesta.getResult().getMetadata().getFinishReason();
        Usage uso = respuesta.getMetadata().getUsage();

        // Por partes, según las genera el proveedor (cap. 18)
        Flux<String> partes = chat.prompt().user("Hola").stream().content();

        anota("texto", texto);
        anota("contenido", contenido);
        anota("motivo", motivo);
        anota("uso", uso.getPromptTokens() + "/" + uso.getCompletionTokens());
        anota("partes", String.join("|", partes.collectList().block()));
    }

    // En cada ChatClient hecho con el Builder inyectado (cap. 5)
    @Bean
    ChatClientBuilderCustomizer conRegistro(RegistroSalidasAdvisor r) {
        return builder -> builder.defaultAdvisors(r);
    }

    void advisors() {
        // Un dato para los advisors de esta llamada (cap. 5)
        chat.prompt().user("Hola")
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA, "pregunta"))
            .call()
            .content();

        // Memoria de conversación, por sesión (cap. 11)
        ChatClient conMemoria = builder
            .defaultAdvisors(SessionAdvisors.builder(sesiones)
                .memory(m -> m.eventFilter(EventFilter.lastN(20)))
                .build())
            .build();
        conMemoria.prompt().user("¿Cuánto dura la pila del ratón?")
            .advisors(SessionAdvisors.session("raton-1"))
            .call()
            .content();
        conMemoria.prompt().user("¿Y la garantía?")
            .advisors(SessionAdvisors.session("raton-1"))
            .call()
            .content();
    }

    record Ficha(@NotBlank String nombre,
            @Schema(nullable = true) @Positive Double precio) {
    }

    void salidaEstructurada() {
        // Del texto al record: el esquema viaja en el prompt
        Ficha ficha = chat.prompt().user("Ficha del ratón: 9,90 €")
            .call()
            .entity(Ficha.class);

        // Con la ChatResponse, para leer el uso y el motivo de parada
        ResponseEntity<ChatResponse, Ficha> conDatos = chat.prompt()
            .user("Ficha del ratón: 9,90 €")
            .call()
            .responseEntity(Ficha.class);

        // El esquema, aparte y con strict: lo impone el proveedor
        Ficha estricta = chat.prompt().user("Ficha del ratón: 9,90 €")
            .call()
            .entity(Ficha.class, spec -> spec.useProviderStructuredOutput());

        // Repite la llamada si el JSON no cumple el esquema
        var validador = StructuredOutputValidationAdvisor.builder()
            .outputType(Ficha.class)
            .maxRepeatAttempts(2)
            .build();
        Ficha validada = chat.prompt().user("Ficha del ratón: 9,90 €")
            .advisors(validador)
            .call()
            .entity(Ficha.class);

        // Las reglas de negocio, en tu código
        var errores = validator.validate(validada);

        anota("ficha", ficha.toString());
        anota("conDatos", conDatos.entity().toString());
        anota("estricta", estricta.toString());
        anota("validada", validada.toString());
        anota("errores", errores.toString());
    }

    void documentos() {
        float[] vector = embeddings.embed("algo para escribir");

        almacen.add(List.of(Document.builder()
            .text("Teclado mecánico")
            .metadata(Map.of("fuente", "catalogo", "producto_id", 1))
            .build()));

        List<Document> cercanos = almacen.similaritySearch(SearchRequest.builder()
            .query("algo para escribir")
            .topK(4)
            .similarityThreshold(0.80)
            .filterExpression("producto_id == 1")
            .build());
        Double similitud =
            cercanos.isEmpty() ? null : cercanos.getFirst().getScore();

        // Borra todo lo de una fuente, con un filtro en Java (cap. 8)
        almacen.delete(new FilterExpressionBuilder()
            .eq("fuente", "catalogo").build());

        anota("dimensiones", String.valueOf(vector.length));
        anota("cercanos", String.valueOf(cercanos.size()));
        anota("similitud", String.valueOf(similitud));
    }

    void trocear(List<Document> documentos) {
        var divisor = TokenTextSplitter.builder()
            .withChunkSize(400)
            .withChunkOverlap(0)
            .build();
        List<Document> fragmentos = divisor.apply(documentos);

        anota("fragmentos", String.valueOf(fragmentos.size()));
        anota("enUnaLinea", QuestionAnswerAdvisor.builder(almacen).build()
            .getName());
    }

    void rag() {
        var rag = RetrievalAugmentationAdvisor.builder()
            .documentRetriever(VectorStoreDocumentRetriever.builder()
                .vectorStore(almacen)
                .topK(4)
                .similarityThreshold(0.80)
                .build())
            .queryAugmenter(ContextualQueryAugmenter.builder()
                .promptTemplate(new PromptTemplate(RESPONDER_CON_CITAS))
                .documentFormatter(DocumentosService::conSuFuente)
                .allowEmptyContext(false)
                .emptyContextPromptTemplate(new PromptTemplate(SIN_FUENTE))
                .build())
            .build();

        ResponseEntity<ChatResponse, Respuesta> r = chat.prompt()
            .user("¿Cuánto dura la pila del ratón?")
            .advisors(rag)
            .advisors(a -> a.param(VectorStoreDocumentRetriever.FILTER_EXPRESSION,
                new FilterExpressionBuilder().eq("producto_id", 3).build()))
            .call()
            .responseEntity(Respuesta.class);
        List<Document> recuperados = r.response().getMetadata()
            .getOrDefault(RetrievalAugmentationAdvisor.DOCUMENT_CONTEXT,
                List.of());

        anota("respuesta", r.entity().toString());
        anota("recuperados", String.valueOf(recuperados.size()));
    }

    Object reescritura() {
        var reescritura = CompressionQueryTransformer.builder()
            .chatClientBuilder(builder.clone())
            .promptTemplate(new PromptTemplate(REESCRIBIR))
            .build();
        return reescritura;
    }

    @Tool(description = "Devuelve el producto con ese identificador.")
    public Producto consultarProducto(
            @ToolParam(description = "Identificador del producto") long id,
            ToolContext contexto) {
        Object usuario = contexto.getContext().get("usuario");
        log.info("Producto {} para {}", id, usuario);
        return productos.findById(id).orElseThrow();
    }

    void herramientas() {
        ChatResponse resultado = chat.prompt()
            .user("¿Cuánto cuesta el producto 3?")
            .tools(herramientas)
            .toolContext(Map.of("usuario", "lucia.ferrer"))
            .call()
            .chatResponse();
        List<String> esperan = ToolCallDecisions.awaitingDecision(resultado);
        boolean limite = ToolCallLimitExceededException.FINISH_REASON
            .equals(resultado.getResult().getMetadata().getFinishReason());

        anota("resultado", resultado.getResult().getOutput().getText());
        anota("esperan", esperan.toString());
        anota("limite", String.valueOf(limite));
    }

    @McpTool(description = "Devuelve todos los productos.",
        annotations = @McpAnnotations(readOnlyHint = true,
            openWorldHint = false))
    public List<Producto> listarProductos() {
        return productos.findAll();
    }

    @McpResource(uri = "manual://catalogo/{producto}", name = "manual",
        mimeType = "text/markdown")
    public String manual(String producto) {
        // El del 15 valida el producto y lee su manual
        return "# " + producto;
    }

    void clienteMcp() {
        List<ToolCallback> remotas = List.of(mcp.getToolCallbacks());
        chat.prompt().user("¿Qué cuesta menos de 50 euros?")
            .tools(remotas)
            .call()
            .content();

        anota("remotas", String.valueOf(remotas.size()));
    }
}

class AvisoAdvisor implements CallAdvisor {

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest peticion,
            CallAdvisorChain cadena) {
        return cadena.nextCall(peticion);
    }

    @Override
    public String getName() {
        return "AvisoAdvisor";
    }

    @Override
    public int getOrder() {
        return Ordered.LOWEST_PRECEDENCE - 500;
    }
}
