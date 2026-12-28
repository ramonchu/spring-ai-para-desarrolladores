package com.ejemplo.catalogo.asistente;

import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.ResponseEntity;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.chat.prompt.PromptTemplate;
import org.springframework.ai.document.Document;
import org.springframework.ai.rag.advisor.RetrievalAugmentationAdvisor;
import org.springframework.ai.rag.generation.augmentation.ContextualQueryAugmenter;
import org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.FilterExpressionBuilder;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Responde a una pregunta con los fragmentos que devuelve la
 * recuperación, con las citas de los que ha usado, comprobadas contra
 * lo recuperado. Sin fragmentos, responde que no lo sabe.
 */
@Service
public class DocumentosService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");
    private static final Resource RESPONDER_CON_CITAS =
        new ClassPathResource("prompts/responder-con-citas.st");
    private static final Resource SIN_FUENTE =
        new ClassPathResource("prompts/sin-fuente.st");

    private final ChatClient chatClient;

    public DocumentosService(ChatClient.Builder builder,
            VectorStore almacen,
            @Value("${asistente.documentos.top-k}") int topK,
            @Value("${asistente.documentos.umbral}") double umbral) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor(),
                rag(almacen, topK, umbral).build())
            .build();
    }

    /**
     * El RAG del capítulo 9, sin construir: lo usa también
     * ConversacionService.
     */
    static RetrievalAugmentationAdvisor.Builder rag(VectorStore almacen,
            int topK, double umbral) {
        var recuperador = VectorStoreDocumentRetriever.builder()
            .vectorStore(almacen)
            .topK(topK)
            .similarityThreshold(umbral)
            .build();
        var aumentador = ContextualQueryAugmenter.builder()
            .promptTemplate(new PromptTemplate(RESPONDER_CON_CITAS))
            .documentFormatter(DocumentosService::conSuFuente)
            .allowEmptyContext(false)
            .emptyContextPromptTemplate(new PromptTemplate(SIN_FUENTE))
            .build();
        return RetrievalAugmentationAdvisor.builder()
            .documentRetriever(recuperador)
            .queryAugmenter(aumentador);
    }

    public Respuesta responder(String pregunta, Integer productoId) {
        Contestada contestada = contestar(pregunta, productoId);
        return comprobada(contestada.respuesta(), contestada.recuperados());
    }

    /** La respuesta del modelo y los fragmentos que se le dieron. */
    record Contestada(Respuesta respuesta, List<Document> recuperados) {
    }

    /**
     * La respuesta y lo recuperado, sin comprobar las citas: la usa la
     * evaluación, que anota una cita no recuperada en lugar de lanzar
     * CitaNoRecuperada.
     */
    Contestada contestar(String pregunta, Integer productoId) {
        ResponseEntity<ChatResponse, Respuesta> respuesta =
            chatClient.prompt()
                .user(pregunta)
                .options(ChatOptions.builder().maxTokens(4000))
                .advisors(a -> {
                    a.param(RegistroSalidasAdvisor.ETIQUETA, "documentos");
                    if (productoId != null) {
                        a.param(VectorStoreDocumentRetriever.FILTER_EXPRESSION,
                            new FilterExpressionBuilder()
                                .eq("producto_id", productoId).build());
                    }
                })
                .call()
                .responseEntity(Respuesta.class);
        List<Document> recuperados = respuesta.response().getMetadata()
            .getOrDefault(RetrievalAugmentationAdvisor.DOCUMENT_CONTEXT,
                List.of());
        return new Contestada(respuesta.entity(), recuperados);
    }

    /** Cada cita, de un fragmento recuperado; si no, CitaNoRecuperada. */
    static Respuesta comprobada(Respuesta respuesta,
            List<Document> recuperados) {
        Set<Cita> fuentes = recuperados.stream()
            .map(Cita::de)
            .collect(Collectors.toSet());
        for (Cita cita : respuesta.citas()) {
            if (!fuentes.contains(cita)) {
                throw new CitaNoRecuperada(cita);
            }
        }
        return respuesta;
    }

    /** Los fragmentos, cada uno con su fuente y su sección delante. */
    static String conSuFuente(List<Document> fragmentos) {
        return fragmentos.stream()
            .map(f -> "Fuente: " + f.getMetadata().get("fuente")
                + "\nSección: " + f.getMetadata().get("seccion")
                + "\n\n" + f.getText())
            .collect(Collectors.joining("\n\n"));
    }
}
