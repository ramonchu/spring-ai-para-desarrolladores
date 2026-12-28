package com.ejemplo.catalogo.asistente;

import java.util.List;
import java.util.Map;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.model.tool.ToolCallDecisions;
import org.springframework.ai.model.tool.ToolCallLimitExceededException;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Responde a una petición con las herramientas de catalogo: el modelo
 * pide las que necesita, Spring AI las ejecuta y le devuelve el
 * resultado, y la respuesta lleva las llamadas que pidió. Quién pregunta
 * llega a las herramientas por ToolContext, sin pasar por el modelo.
 */
@Service
public class PeticionesService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");

    private final ChatClient chatClient;
    private final HerramientasCatalogo herramientas;
    private final HerramientasAlta altas;

    public PeticionesService(ChatClient.Builder builder,
            HerramientasCatalogo herramientas, HerramientasAlta altas) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
        this.herramientas = herramientas;
        this.altas = altas;
    }

    public RespuestaPeticion responder(String peticion, String usuario) {
        var llamadas = new LlamadasAdvisor();
        ChatResponse respuesta = chatClient.prompt()
            .user(peticion)
            .tools(herramientas, altas)
            .toolContext(Map.of(HerramientasAlta.USUARIO, usuario))
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(llamadas)
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "peticion"))
            .call()
            .chatResponse();
        List<String> esperan = ToolCallDecisions.awaitingDecision(respuesta);
        if (!esperan.isEmpty()) {
            throw new ConfirmacionPendiente(esperan, llamadas.pedidas());
        }
        Generation resultado = respuesta.getResult();
        String texto = resultado.getOutput().getText();
        // ToolCallingAdvisor no deja salir ToolCallLimitExceededException:
        // devuelve su aviso como texto, con este motivo de parada.
        if (ToolCallLimitExceededException.FINISH_REASON.equals(
                resultado.getMetadata().getFinishReason())) {
            throw new LimiteDeLlamadas(texto, llamadas.pedidas());
        }
        return new RespuestaPeticion(texto, llamadas.pedidas());
    }
}
