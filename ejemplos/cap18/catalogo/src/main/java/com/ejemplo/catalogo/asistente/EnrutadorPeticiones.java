package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.List;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

/**
 * Reparte una petición en tareas con una llamada al modelo, que devuelve
 * la categoría de cada una, y lleva cada tarea a su camino: el alta, al
 * encadenado; la consulta, al bucle de herramientas; la reclamación, a
 * DocumentosService. Lo que no es de ninguna, a ninguno. El reparto puede
 * ir a otro modelo que el de las tareas: asistente.enrutado.modelo.
 */
@Service
public class EnrutadorPeticiones {

    private static final Resource ENRUTAR =
        new ClassPathResource("prompts/enrutar.st");

    static final String NO_ATENDIDA =
        "El asistente de catalogo no atiende esta petición.";

    public enum Categoria { alta, consulta, reclamacion, otra }

    /** Una de las cosas que pide la petición, con su parte del texto. */
    public record Tarea(Categoria categoria, String texto) {
    }

    /** La salida estructurada del enrutador. */
    record Reparto(List<Tarea> tareas) {
    }

    private final ChatClient chatClient;
    private final AltaEncadenada encadenado;
    private final PeticionesService peticiones;
    private final DocumentosService documentos;
    private final String modelo;

    /** Con el modelo de chat de la configuración, como en el capítulo 14. */
    public EnrutadorPeticiones(ChatClient.Builder builder,
            AltaEncadenada encadenado, PeticionesService peticiones,
            DocumentosService documentos) {
        this(builder, encadenado, peticiones, documentos, "");
    }

    /** El reparto con el modelo dado; vacío, con el de chat. */
    @Autowired
    public EnrutadorPeticiones(ChatClient.Builder builder,
            AltaEncadenada encadenado, PeticionesService peticiones,
            DocumentosService documentos,
            @Value("${asistente.enrutado.modelo}") String modelo) {
        this.chatClient = builder
            .defaultSystem(ENRUTAR)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
        this.encadenado = encadenado;
        this.peticiones = peticiones;
        this.documentos = documentos;
        this.modelo = modelo;
    }

    /** Una llamada: las tareas de la petición, cada una con su categoría. */
    public List<Tarea> enrutar(String peticion) {
        var opciones = ChatOptions.builder().maxTokens(4000);
        if (!modelo.isBlank()) {
            opciones.model(modelo);
        }
        Reparto reparto = chatClient.prompt()
            .user(peticion)
            .options(opciones)
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "enrutar"))
            .call()
            .entity(Reparto.class);
        return reparto.tareas() == null ? List.of() : reparto.tareas();
    }

    /** Enruta y atiende cada tarea, con lo que ha costado todo. */
    public RespuestaEnrutada atender(String peticion, String usuario) {
        var cuenta = new Cuenta();
        List<RespuestaEnrutada.Parte> partes = ScopedValue
            .where(Cuenta.ACTUAL, cuenta)
            .call(() -> {
                var hechas = new ArrayList<RespuestaEnrutada.Parte>();
                for (Tarea tarea : enrutar(peticion)) {
                    hechas.add(new RespuestaEnrutada.Parte(tarea.categoria(),
                        tarea.texto(), atender(tarea, peticion, usuario)));
                }
                return hechas;
            });
        return new RespuestaEnrutada(partes, cuenta.coste());
    }

    /**
     * El camino de cada categoría. El alta lleva la petición entera,
     * porque la ficha sale del correo que viene con ella.
     */
    private Object atender(Tarea tarea, String peticion, String usuario) {
        return switch (tarea.categoria()) {
            case alta -> encadenado.darDeAlta(peticion, usuario);
            case consulta -> peticiones.responder(tarea.texto(), usuario);
            case reclamacion -> documentos.responder(tarea.texto(), null);
            case otra -> NO_ATENDIDA;
        };
    }
}
