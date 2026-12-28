package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Responde a una petición con las herramientas de catalogo: el modelo
 * pide las que necesita, Spring AI las ejecuta y le devuelve el
 * resultado, y la respuesta lleva las llamadas que pidió.
 */
@Service
public class PeticionesService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");

    private final ChatClient chatClient;
    private final HerramientasCatalogo herramientas;

    public PeticionesService(ChatClient.Builder builder,
            HerramientasCatalogo herramientas) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
        this.herramientas = herramientas;
    }

    public RespuestaPeticion responder(String peticion) {
        var llamadas = new LlamadasAdvisor();
        ChatResponse respuesta = chatClient.prompt()
            .user(peticion)
            .tools(herramientas)
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(llamadas)
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "peticion"))
            .call()
            .chatResponse();
        return new RespuestaPeticion(
            respuesta.getResult().getOutput().getText(), llamadas.pedidas());
    }
}
