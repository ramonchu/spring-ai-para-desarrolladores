package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.client.advisor.vectorstore.QuestionAnswerAdvisor;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Responde a una pregunta con los fragmentos de los manuales y las
 * políticas que trae QuestionAnswerAdvisor, con su configuración por
 * defecto.
 */
@Service
public class DocumentosService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");

    private final ChatClient chatClient;

    public DocumentosService(ChatClient.Builder builder,
            VectorStore almacen) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor(),
                QuestionAnswerAdvisor.builder(almacen).build())
            .build();
    }

    public String responder(String pregunta) {
        return chatClient.prompt()
            .user(pregunta)
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "documentos"))
            .call()
            .content();
    }
}
