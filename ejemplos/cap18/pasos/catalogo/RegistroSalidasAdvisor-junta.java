package com.ejemplo.catalogo.asistente;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.FileAlreadyExistsException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.Function;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClientAttributes;
import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.ai.chat.client.advisor.api.StreamAdvisor;
import org.springframework.ai.chat.client.advisor.api.StreamAdvisorChain;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.ToolResponseMessage;
import org.springframework.ai.chat.metadata.ChatGenerationMetadata;
import org.springframework.ai.chat.metadata.Usage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.openai.OpenAiChatOptions;
import org.springframework.core.Ordered;

import reactor.core.publisher.Flux;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/**
 * Guarda cada llamada al modelo en carpeta/AAAA-MM-DD/, un fichero JSON por
 * llamada: el prompt y su hash, los modelos pedido y servido, el
 * identificador fechado, las opciones, la respuesta y la fecha. No guarda
 * la clave ni ninguna cabecera. Con herramientas, cada vuelta del bucle es
 * una llamada, y las llamadas a herramientas y sus resultados se guardan
 * como texto del mensaje. Una llamada por partes se guarda con el texto de
 * todas juntas.
 */
public class RegistroSalidasAdvisor implements CallAdvisor, StreamAdvisor {

    /** Parámetro de cada llamada: la etiqueta del nombre del fichero. */
    public static final String ETIQUETA = "registro-salidas.etiqueta";

    /**
     * Más cerca del modelo que StructuredOutputValidationAdvisor
     * (LOWEST_PRECEDENCE - 2000): guarda también cada llamada que repite.
     */
    public static final int ORDEN = Ordered.LOWEST_PRECEDENCE - 1000;

    private static final Logger log =
        LoggerFactory.getLogger(RegistroSalidasAdvisor.class);
    private static final DateTimeFormatter HORA =
        DateTimeFormatter.ofPattern("HHmmss-SSS");

    private final Path carpeta;
    private final Function<String, Optional<String>> fechados;
    private final Clock reloj;

    public RegistroSalidasAdvisor(Path carpeta,
            Function<String, Optional<String>> fechados, Clock reloj) {
        this.carpeta = carpeta;
        this.fechados = fechados;
        this.reloj = reloj;
    }

    @Override
    public String getName() {
        return "RegistroSalidasAdvisor";
    }

    @Override
    public int getOrder() {
        return ORDEN;
    }

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest llamada,
            CallAdvisorChain cadena) {
        ZonedDateTime fecha =
            ZonedDateTime.now(reloj).truncatedTo(ChronoUnit.MILLIS);
        ChatClientResponse respuesta;
        try {
            respuesta = cadena.nextCall(llamada);
        } catch (RuntimeException e) {
            guardar(fecha, llamada, null, e);
            throw e;
        }
        guardar(fecha, llamada, respuesta.chatResponse(), null);
        return respuesta;
    }

    /**
     * Junta todas las partes en una lista, guarda la llamada entera y
     * devuelve las partes.
     */
    @Override
    public Flux<ChatClientResponse> adviseStream(ChatClientRequest llamada,
            StreamAdvisorChain cadena) {
        ZonedDateTime fecha =
            ZonedDateTime.now(reloj).truncatedTo(ChronoUnit.MILLIS);
        return cadena.nextStream(llamada)
            .collectList()
            .flatMapMany(partes -> {
                guardar(fecha, llamada, juntas(partes), null);
                return Flux.fromIterable(partes);
            });
    }

    /** El texto de todas las partes, con los datos de la última. */
    private static ChatResponse juntas(List<ChatClientResponse> partes) {
        StringBuilder texto = new StringBuilder();
        ChatResponse ultima = null;
        for (ChatClientResponse parte : partes) {
            ChatResponse r = parte.chatResponse();
            if (r == null) {
                continue;
            }
            ultima = r;
            if (r.getResult() != null
                    && r.getResult().getOutput().getText() != null) {
                texto.append(r.getResult().getOutput().getText());
            }
        }
        if (ultima == null) {
            return null;
        }
        ChatGenerationMetadata metadatos = ultima.getResult() == null
            ? ChatGenerationMetadata.builder().build()
            : ultima.getResult().getMetadata();
        return new ChatResponse(List.of(new Generation(
            new AssistantMessage(texto.toString()), metadatos)),
            ultima.getMetadata());
    }

    public record Mensaje(String tipo, String texto) {
    }

    public record Salida(String fecha, String etiqueta, String hashPrompt,
            String modeloPedido, String modeloServido,
            String identificadorFechado, Map<String, Object> opciones,
            List<Mensaje> mensajes, String formato, String respuesta,
            String motivoParada, Integer tokensEntrada,
            Integer tokensSalida, String error) {
    }

    private void guardar(ZonedDateTime fecha, ChatClientRequest llamada,
            ChatResponse respuesta, Throwable error) {
        List<Mensaje> mensajes = new ArrayList<>();
        for (Message m : llamada.prompt().getInstructions()) {
            mensajes.add(new Mensaje(m.getMessageType().getValue(),
                texto(m)));
        }
        String formato = (String) llamada.context()
            .get(ChatClientAttributes.OUTPUT_FORMAT.getKey());
        String hash = hash(mensajes, formato);
        String etiqueta = String.valueOf(
            llamada.context().getOrDefault(ETIQUETA, "llamada"));
        ChatOptions opciones = llamada.prompt().getOptions();
        String servido = null;
        String texto = null;
        String motivo = null;
        Integer entrada = null;
        Integer salida = null;
        if (respuesta != null) {
            servido = respuesta.getMetadata().getModel();
            Usage uso = respuesta.getMetadata().getUsage();
            entrada = uso.getPromptTokens();
            salida = uso.getCompletionTokens();
            if (respuesta.getResult() != null) {
                texto = texto(respuesta.getResult().getOutput());
                motivo = respuesta.getResult().getMetadata()
                    .getFinishReason();
            }
        }
        String fechado = servido == null ? null
            : fechados.apply(servido).orElse(null);
        var registro = new Salida(fecha.toOffsetDateTime().toString(),
            etiqueta, hash, opciones == null ? null : opciones.getModel(),
            servido, fechado, opciones(opciones), mensajes, formato, texto,
            motivo, entrada, salida,
            error == null ? null : error.getClass().getName() + ": "
                + error.getMessage());
        Path dia = carpeta.resolve(fecha.toLocalDate().toString());
        String nombre = fecha.format(HORA) + "-" + etiqueta + "-"
            + hash.substring("sha256:".length(), 15);
        try {
            Files.createDirectories(dia);
            escribir(dia, nombre, JsonMapper.shared()
                .writerWithDefaultPrettyPrinter()
                .writeValueAsString(registro));
        } catch (IOException | JacksonException e) {
            log.warn("No se ha guardado la salida {} en {}: {}", nombre, dia,
                e.getMessage());
        }
    }

    /**
     * El texto del mensaje; el de una petición de llamada lleva además una
     * línea por llamada, y el de un resultado, una por herramienta.
     */
    private static String texto(Message m) {
        List<String> lineas = new ArrayList<>();
        if (m.getText() != null && !m.getText().isEmpty()) {
            lineas.add(m.getText());
        }
        if (m instanceof AssistantMessage a) {
            for (AssistantMessage.ToolCall llamada : a.getToolCalls()) {
                lineas.add("Llamada a " + llamada.name() + ": "
                    + llamada.arguments());
            }
        }
        if (m instanceof ToolResponseMessage t) {
            for (ToolResponseMessage.ToolResponse r : t.getResponses()) {
                lineas.add("Resultado de " + r.name() + ": "
                    + r.responseData());
            }
        }
        return lineas.isEmpty() ? m.getText() : String.join("\n", lineas);
    }

    /** nombre.json, o nombre-2.json si ya hay uno en el mismo milisegundo. */
    private static void escribir(Path dia, String nombre, String json)
            throws IOException {
        for (int n = 1; ; n++) {
            Path fichero = dia.resolve(
                (n == 1 ? nombre : nombre + "-" + n) + ".json");
            try {
                Files.writeString(fichero, json + "\n",
                    StandardOpenOption.CREATE_NEW);
                return;
            } catch (FileAlreadyExistsException e) {
                // otra llamada con el mismo prompt en el mismo milisegundo
            }
        }
    }

    private static Map<String, Object> opciones(ChatOptions opciones) {
        Map<String, Object> elegidas = new LinkedHashMap<>();
        if (opciones == null) {
            return elegidas;
        }
        elegidas.put("temperature", opciones.getTemperature());
        elegidas.put("maxTokens", opciones.getMaxTokens());
        if (opciones instanceof OpenAiChatOptions openAi) {
            elegidas.put("seed", openAi.getSeed());
        }
        return elegidas;
    }

    private static String hash(List<Mensaje> mensajes, String formato) {
        try {
            MessageDigest sha = MessageDigest.getInstance("SHA-256");
            for (Mensaje m : mensajes) {
                sha.update((m.tipo() + "\n" + m.texto() + "\n")
                    .getBytes(StandardCharsets.UTF_8));
            }
            if (formato != null) {
                sha.update(formato.getBytes(StandardCharsets.UTF_8));
            }
            return "sha256:" + HexFormat.of().formatHex(sha.digest());
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
