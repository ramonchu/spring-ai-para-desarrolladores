package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Arrays;
import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.ToolResponseMessage;
import org.springframework.ai.mcp.modern.client.McpModernConnectionInfo;
import org.springframework.ai.mcp.modern.client.SyncModernMcpConnection;
import org.springframework.ai.mcp.modern.client.SyncModernMcpToolCallbackProvider;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;

import io.modelcontextprotocol.modern.McpSchema.Implementation;
import io.modelcontextprotocol.modern.McpSchema.TextResourceContents;
import io.modelcontextprotocol.modern.client.McpClient;
import io.modelcontextprotocol.modern.client.McpSyncClient;
import io.modelcontextprotocol.modern.client.transport.HttpClientMcpTransport;

/**
 * Servidor y cliente MCP en la misma prueba: catalogo arranca en un puerto
 * libre y un cliente MCP le habla por HTTP con la revisión 2026-07-28. El
 * modelo es ModeloFalso: ninguna petición sale al proveedor.
 */
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT)
@Import(PostgresDePrueba.class)
@ExtendWith(OutputCaptureExtension.class)
class Cap15Test {

    static final String RESPUESTA = "Respuesta fija de ModeloFalso.";

    @LocalServerPort
    int puerto;

    McpSyncClient cliente;
    SyncModernMcpToolCallbackProvider herramientasMcp;

    @BeforeEach
    void conectar() {
        var transporte = HttpClientMcpTransport
            .builder("http://localhost:" + puerto + "/mcp").build();
        var informacion = Implementation.builder("cap15-test", "1.0.0")
            .build();
        cliente = McpClient.sync(transporte).clientInfo(informacion).build();
        herramientasMcp = SyncModernMcpToolCallbackProvider.builder()
            .connection(SyncModernMcpConnection.shared(
                new McpModernConnectionInfo("catalogo", informacion),
                cliente))
            .build();
    }

    static List<String> nombres(ToolCallback[] herramientas) {
        return Arrays.stream(herramientas)
            .map(h -> h.getToolDefinition().name())
            .toList();
    }

    @Test
    void elClienteDescubreSoloLasCuatroDeLectura() {
        assertThat(nombres(herramientasMcp.getToolCallbacks()))
            .containsExactlyInAnyOrder("catalogo_consultarProducto",
                "catalogo_buscarPorNombre", "catalogo_buscarProductos",
                "catalogo_listarProductos");
    }

    @Test
    void laLlamadaDelModeloLlegaAlServidor(CapturedOutput salida) {
        var modelo = new ModeloFalso(
            Cap12Test.pide("catalogo_buscarProductos",
                "{\"precioMaximo\": 50}"),
            new AssistantMessage(RESPUESTA));

        String texto = ChatClient.builder(modelo).build().prompt()
            .user("¿Qué productos cuestan menos de 50 euros?")
            .tools(List.of(herramientasMcp.getToolCallbacks()))
            .call()
            .content();

        assertThat(texto).isEqualTo(RESPUESTA);
        assertThat(modelo.llamadas()).isEqualTo(2);
        var resultado = (ToolResponseMessage) modelo.ultimoPrompt()
            .getInstructions().getLast();
        assertThat(resultado.getResponses()).singleElement()
            .satisfies(r -> assertThat(r.responseData())
                .contains("Ratón inalámbrico", "Cable HDMI")
                .doesNotContain("Teclado mecánico"));
        assertThat(salida.getOut())
            .contains("Herramienta buscarProductos, precioMaximo 50.0");
    }

    @Test
    void losManualesSeLeenComoRecursos() {
        var plantillas = cliente.resourceTemplates().list()
            .resourceTemplates();
        assertThat(plantillas).singleElement()
            .satisfies(p -> assertThat(p.uriTemplate())
                .isEqualTo("manual://catalogo/{producto}"));

        var leido = cliente.resource("manual://catalogo/raton").read();

        assertThat(leido.contents()).singleElement()
            .isInstanceOfSatisfying(TextResourceContents.class, t ->
                assertThat(t.text()).startsWith("# Ratón inalámbrico"));
    }
}
