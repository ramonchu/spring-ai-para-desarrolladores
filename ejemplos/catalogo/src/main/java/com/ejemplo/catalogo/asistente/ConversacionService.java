package com.ejemplo.catalogo.asistente;

import java.util.List;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.ResponseEntity;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.document.Document;
import org.springframework.ai.chat.prompt.PromptTemplate;
import org.springframework.ai.rag.advisor.RetrievalAugmentationAdvisor;
import org.springframework.ai.rag.preretrieval.query.transformation.CompressionQueryTransformer;
import org.springframework.ai.session.EventFilter;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.session.advisor.SessionAdvisors;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

import reactor.core.publisher.Flux;

/**
 * Responde a cada mensaje de una conversación con los mensajes
 * anteriores de esa conversación y con los fragmentos que recupera el
 * RAG del capítulo 9, con sus citas comprobadas. Antes de recuperar,
 * el modelo reescribe la pregunta con la conversación, para que se
 * entienda sola. De la conversación manda solo los últimos eventos,
 * con el turno del primero entero.
 */
@Service
public class ConversacionService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");
    private static final Resource REESCRIBIR =
        new ClassPathResource("prompts/reescribir-pregunta.st");

    private final ChatClient chatClient;

    public ConversacionService(ChatClient.Builder builder,
            SessionService sesiones, VectorStore almacen,
            @Value("${asistente.documentos.top-k}") int topK,
            @Value("${asistente.documentos.umbral}") double umbral,
            @Value("${asistente.conversaciones.ultimos-eventos}")
            int ultimosEventos) {
        // Antes de añadir nada al builder: sin la sesión ni el sistema.
        var reescritura = CompressionQueryTransformer.builder()
            .chatClientBuilder(builder.clone().defaultAdvisors(a -> a.param(
                RegistroSalidasAdvisor.ETIQUETA, "reescritura")))
            .promptTemplate(new PromptTemplate(REESCRIBIR))
            .build();
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .defaultAdvisors(SessionAdvisors.builder(sesiones)
                .memory(m -> m.eventFilter(EventFilter.lastN(ultimosEventos)))
                .build())
            .defaultAdvisors(DocumentosService.rag(almacen, topK, umbral)
                .queryTransformers(reescritura)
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

    /**
     * La misma conversación y la misma recuperación, con la respuesta por
     * partes: cada elemento del flujo es el texto de una parte, según la
     * devuelve el proveedor. Sin entity(): no hay respuesta entera que
     * convertir ni citas que comprobar hasta que llega la última parte.
     */
    public Flux<String> responderPorPartes(String conversacion,
            String mensaje) {
        return chatClient.prompt()
            .user(mensaje)
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(SessionAdvisors.session(conversacion))
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "por-partes"))
            .stream()
            .content();
    }
}
