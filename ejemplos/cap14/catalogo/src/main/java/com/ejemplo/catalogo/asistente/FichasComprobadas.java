package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.client.advisor.StructuredOutputValidationAdvisor;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

import jakarta.validation.ConstraintViolationException;
import tools.jackson.databind.json.JsonMapper;

/**
 * El evaluador-optimizador de la ficha: FichasService la extrae, una
 * segunda llamada al modelo comprueba si está completa frente al correo y,
 * si no lo está, otra ronda extrae de nuevo con los fallos que encontró.
 * Una ficha que no pasa la validación vuelve con los fallos de la
 * validación, sin segunda llamada. Como mucho, topeRondas rondas. La
 * respuesta del evaluador se repite como la de FichasService
 * (StructuredOutputValidationAdvisor) si no es la forma pedida: eso es
 * repetir la llamada, no otra ronda.
 */
@Service
public class FichasComprobadas {

    /** Las rondas que se permiten por correo. */
    static final int TOPE_RONDAS = 3;

    private static final Resource COMPROBAR =
        new ClassPathResource("prompts/comprobar-ficha.st");

    /** La salida estructurada del evaluador. */
    record Comprobacion(boolean completa, List<String> fallos) {
    }

    /** Una ronda: la ficha extraída (null si no pasó la validación) y sus fallos. */
    public record Ronda(int numero, FichaProducto ficha, List<String> fallos) {
    }

    /** La última ficha extraída, si el evaluador la dio por buena, y las rondas. */
    public record Resultado(FichaProducto ficha, boolean completa,
            List<Ronda> rondas) {
    }

    private final FichasService fichas;
    private final ChatClient chatClient;
    private final int topeRondas;

    @Autowired
    public FichasComprobadas(FichasService fichas, ChatClient.Builder builder) {
        this(fichas, builder, TOPE_RONDAS);
    }

    FichasComprobadas(FichasService fichas, ChatClient.Builder builder,
            int topeRondas) {
        this.fichas = fichas;
        this.chatClient = builder
            .defaultSystem(COMPROBAR)
            .defaultAdvisors(
                new SimpleLoggerAdvisor(),
                StructuredOutputValidationAdvisor.builder()
                    .outputType(Comprobacion.class)
                    .maxRepeatAttempts(2)
                    .build())
            .build();
        this.topeRondas = topeRondas;
    }

    public Resultado extraer(String correo) {
        List<Ronda> rondas = new ArrayList<>();
        String texto = correo;
        FichaProducto ultima = null;
        for (int numero = 1; numero <= topeRondas; numero++) {
            FichaProducto ficha;
            List<String> fallos;
            try {
                ficha = fichas.extraer(texto);
                fallos = comprobar(correo, ficha);
            } catch (ConstraintViolationException e) {
                ficha = null;
                fallos = e.getConstraintViolations().stream()
                    .map(v -> v.getPropertyPath() + ": " + v.getMessage())
                    .sorted()
                    .toList();
            }
            rondas.add(new Ronda(numero, ficha, fallos));
            if (ficha != null) {
                ultima = ficha;
                if (fallos.isEmpty()) {
                    return new Resultado(ficha, true, rondas);
                }
            }
            texto = conFallos(correo, fallos);
        }
        return new Resultado(ultima, false, rondas);
    }

    /** La segunda llamada: los fallos de la ficha frente al correo. */
    List<String> comprobar(String correo, FichaProducto ficha) {
        String mensaje = "Correo:\n\n" + correo + "\n\nFicha:\n\n"
            + JsonMapper.shared().writeValueAsString(ficha);
        Comprobacion comprobacion = chatClient.prompt()
            .user(mensaje)
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "comprobar"))
            .call()
            .entity(Comprobacion.class);
        if (comprobacion.completa()) {
            return List.of();
        }
        List<String> fallos = comprobacion.fallos() == null
            ? List.of() : comprobacion.fallos();
        return fallos.isEmpty() ? List.of("La ficha no está completa") : fallos;
    }

    /** El correo de la ronda siguiente, con los fallos de la anterior. */
    static String conFallos(String correo, List<String> fallos) {
        return correo + "\n\nLa ficha que extrajiste de este correo tenía"
            + " estos fallos; extráela otra vez sin ellos:\n"
            + fallos.stream().map(f -> "- " + f)
                .collect(Collectors.joining("\n"));
    }
}
