package com.ejemplo.catalogo.asistente;

import java.util.List;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.ResponseEntity;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.document.Document;
import org.springframework.ai.rag.advisor.RetrievalAugmentationAdvisor;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.session.advisor.SessionAdvisors;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.Ordered;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Responde a cada mensaje de una conversación con los mensajes
 * anteriores de esa conversación y con los fragmentos que recupera el
 * RAG del capítulo 9, con sus citas comprobadas. Variante con el orden
 * cambiado: el RAG, antes que los advisors de la sesión.
 */
@Service
public class ConversacionService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");

    private final ChatClient chatClient;

    public ConversacionService(ChatClient.Builder builder,
            SessionService sesiones, VectorStore almacen,
            @Value("${asistente.documentos.top-k}") int topK,
            @Value("${asistente.documentos.umbral}") double umbral) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .defaultAdvisors(SessionAdvisors.builder(sesiones).build())
            .defaultAdvisors(DocumentosService.rag(almacen, topK, umbral)
                .order(Ordered.HIGHEST_PRECEDENCE)
                .build())
            .build();
    }

    public Respuesta responder(String conversacion, String mensaje) {
        ResponseEntity<ChatResponse, Respuesta> respuesta =
            chatClient.prompt()
                .user(mensaje)
                .options(ChatOptions.builder().maxTokens(4000))
                .advisors(SessionAdvisors.session(conversacion))
                .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                    "conversacion"))
                .call()
                .responseEntity(Respuesta.class);
        List<Document> recuperados = respuesta.response().getMetadata()
            .getOrDefault(RetrievalAugmentationAdvisor.DOCUMENT_CONTEXT,
                List.of());
        return DocumentosService.comprobada(respuesta.entity(), recuperados);
    }
}
