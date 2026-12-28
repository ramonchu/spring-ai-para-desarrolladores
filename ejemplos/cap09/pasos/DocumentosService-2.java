package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.prompt.ChatOptions;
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
 * recuperación: los topK más cercanos por encima del umbral, solo del
 * manual de un producto si se pide.
 */
@Service
public class DocumentosService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");

    private final ChatClient chatClient;

    public DocumentosService(ChatClient.Builder builder,
            VectorStore almacen,
            @Value("${asistente.documentos.top-k}") int topK,
            @Value("${asistente.documentos.umbral}") double umbral) {
        var recuperador = VectorStoreDocumentRetriever.builder()
            .vectorStore(almacen)
            .topK(topK)
            .similarityThreshold(umbral)
            .build();
        var rag = RetrievalAugmentationAdvisor.builder()
            .documentRetriever(recuperador)
            .queryAugmenter(ContextualQueryAugmenter.builder().build())
            .build();
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor(), rag)
            .build();
    }

    public String responder(String pregunta, Integer productoId) {
        return chatClient.prompt()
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
            .content();
    }
}
