package com.ejemplo.asistentemcp;

import java.util.List;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.mcp.SyncMcpToolCallbackProvider;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/**
 * POST /preguntas con las herramientas de catalogo por MCP y, además, las
 * locales de HerramientasLocales: la del error provocado de los nombres.
 */
@RestController
public class PreguntasController {

    private static final Logger log =
        LoggerFactory.getLogger(PreguntasController.class);

    private final ChatClient chatClient;
    private final SyncMcpToolCallbackProvider herramientasMcp;
    private final HerramientasLocales locales;

    public PreguntasController(ChatClient.Builder builder,
            SyncMcpToolCallbackProvider herramientasMcp,
            HerramientasLocales locales) {
        this.chatClient = builder
            .defaultSystem(new ClassPathResource("prompts/sistema.st"))
            .build();
        this.herramientasMcp = herramientasMcp;
        this.locales = locales;
    }

    @PostMapping(path = "/preguntas", consumes = MediaType.TEXT_PLAIN_VALUE)
    public Respuesta preguntar(@RequestBody String pregunta) {
        List<ToolCallback> herramientas =
            List.of(herramientasMcp.getToolCallbacks());
        List<String> nombres = herramientas.stream()
            .map(h -> h.getToolDefinition().name())
            .toList();
        log.info("Herramientas por MCP: {}", nombres);
        String texto = chatClient.prompt()
            .user(pregunta)
            .tools(locales)
            .tools(herramientas)
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "pregunta"))
            .call()
            .content();
        return new Respuesta(texto, nombres);
    }
}
