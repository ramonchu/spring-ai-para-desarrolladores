package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.EmbeddingsFalsos.vector;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.tuple;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.MessageType;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.document.Document;
import org.springframework.ai.session.SessionService;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.web.servlet.assertj.MockMvcTester;

import com.ejemplo.catalogo.PostgresDePrueba;

@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap11Test {

    // Un fragmento inventado; la primera pregunta está junto a él, y las
    // de seguimiento, lejos.
    static final String MANUAL = """
        # Lámpara de prueba

        ## Especificaciones

        Da 400 lúmenes.""";
    static final String LUMENES = "¿Cuántos lúmenes da la lámpara?";
    static final String GARANTIA = "¿Y la garantía?";
    static final String ENVIO = "¿Y el envío?";
    static final Map<String, float[]> VECTORES = Map.of(
        MANUAL, vector(1, 0, 0),
        LUMENES, vector(1, 0, 0),
        GARANTIA, vector(0, 0, 1),
        ENVIO, vector(0, 0, 1));

    static final String NO_LO_SE = """
        {"texto": "No lo sé.", "citas": []}""";
    static final String ULTIMO = "Último mensaje: ";

    @TestConfiguration(proxyBeanMethods = false)
    static class ConEmbeddingsFalsos {

        @Bean
        @Primary
        EmbeddingsFalsos embeddingsFalsos() {
            return new EmbeddingsFalsos(VECTORES);
        }
    }

    @Autowired
    VectorStore almacen;

    @Autowired
    SessionService sesiones;

    List<Document> fragmentos = List.of(
        new Document(MANUAL, Map.of("fuente", "manuales/7-lampara.md",
            "seccion", "Especificaciones", "producto_id", 7)));

    // A la reescritura le devuelve el último mensaje tal cual; a la
    // pregunta, «No lo sé».
    ModeloFalso modelo = new ModeloFalso(prompt -> {
        String texto = prompt.getUserMessage().getText();
        return esReescritura(prompt)
            ? texto.substring(texto.lastIndexOf(ULTIMO) + ULTIMO.length())
                .strip()
            : NO_LO_SE;
    });

    static boolean esReescritura(Prompt prompt) {
        return prompt.getUserMessage().getText()
            .startsWith("Reescribe el último mensaje");
    }

    @BeforeEach
    void guardar() {
        almacen.add(fragmentos);
    }

    @AfterEach
    void borrar() {
        almacen.delete(fragmentos.stream().map(Document::getId).toList());
    }

    MockMvcTester mvc(int ultimosEventos) {
        var conModeloFalso = new ConversacionService(
            ChatClient.builder(modelo), sesiones, almacen, 4, 0.80,
            ultimosEventos);
        return MockMvcTester.of(new ConversacionController(conModeloFalso));
    }

    /** Manda el mensaje y devuelve lo que llegó al modelo con él. */
    List<Message> enviar(MockMvcTester mvc, String id, String mensaje) {
        assertThat(mvc.post()
            .uri("/asistente/conversaciones/{id}/mensajes", id)
            .contentType("text/plain;charset=UTF-8")
            .content(mensaje)).hasStatusOk();
        return modelo.ultimoPrompt().getInstructions();
    }

    /** El texto de la última reescritura que recibió el modelo. */
    String reescritura() {
        return modelo.prompts().reversed().stream()
            .filter(Cap11Test::esReescritura)
            .findFirst().orElseThrow()
            .getUserMessage().getText();
    }

    static List<String> textos(List<Message> mensajes) {
        return mensajes.stream().map(Message::getText).toList();
    }

    @Test
    void cadaConversacionLlevaSoloSusMensajes() {
        var mvc = mvc(20);
        String a = UUID.randomUUID().toString();
        String b = UUID.randomUUID().toString();

        enviar(mvc, a, LUMENES);
        List<Message> deB = enviar(mvc, b, GARANTIA);
        String reescrituraDeB = reescritura();
        List<Message> deA = enviar(mvc, a, GARANTIA);

        assertThat(reescrituraDeB).doesNotContain(LUMENES);
        assertThat(reescritura()).contains(LUMENES);
        assertThat(deB).extracting(Message::getMessageType)
            .containsExactly(MessageType.SYSTEM, MessageType.USER);
        assertThat(textos(deB)).noneMatch(t -> t.contains(LUMENES));
        assertThat(deA).extracting(Message::getMessageType)
            .containsExactly(MessageType.SYSTEM, MessageType.USER,
                MessageType.ASSISTANT, MessageType.USER);
        assertThat(deA.get(1).getText()).isEqualTo(LUMENES);
    }

    @Test
    void laSesionGuardaLaPreguntaYNoElMensajeAumentado() {
        String id = UUID.randomUUID().toString();

        List<Message> enviado = enviar(mvc(20), id, LUMENES);

        assertThat(enviado.getLast().getText())
            .contains("Fuente: manuales/7-lampara.md", LUMENES);
        assertThat(sesiones.getMessages(id))
            .extracting(Message::getMessageType, Message::getText)
            .containsExactly(tuple(MessageType.USER, LUMENES),
                tuple(MessageType.ASSISTANT, NO_LO_SE));
    }

    @Test
    void elRecorteDejaFueraLosTurnosAnteriores() {
        var mvc = mvc(2);
        String id = UUID.randomUUID().toString();

        enviar(mvc, id, LUMENES);
        enviar(mvc, id, GARANTIA);
        List<Message> tercero = enviar(mvc, id, ENVIO);

        assertThat(textos(tercero)).noneMatch(t -> t.contains(LUMENES))
            .contains(GARANTIA);
    }
}
