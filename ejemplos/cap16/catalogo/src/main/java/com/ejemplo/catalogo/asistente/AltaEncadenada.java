package com.ejemplo.catalogo.asistente;

import java.util.List;
import java.util.Map;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

import com.ejemplo.catalogo.Producto;

import jakarta.validation.ConstraintViolationException;

/**
 * El alta de un correo en pasos fijos, en este orden: clasificar el correo
 * (¿ofrece un producto?), extraer la ficha (FichasService), comprobar si
 * el producto ya está en el catálogo (buscarPorNombre) y proponer el alta
 * (proponerAlta), que una persona confirma después. El código decide el
 * orden y cuándo parar; el modelo solo clasifica y extrae.
 */
@Service
public class AltaEncadenada {

    private static final Resource CLASIFICAR =
        new ClassPathResource("prompts/clasificar-correo.st");

    /** Dónde acaba el correo. */
    public enum Camino {
        no_es_oferta, ficha_no_valida, ya_existe, sin_precio, alta_pendiente,
        ya_resuelta
    }

    /**
     * El camino que tomó, la ficha (si se llegó a extraer), el alta
     * pendiente o el producto que ya existía, y el motivo de parar.
     */
    public record Resultado(Camino camino, FichaProducto ficha,
            AltaPendiente alta, Producto existente, String motivo) {
    }

    /** La salida estructurada del primer paso. */
    record Clasificacion(boolean oferta) {
    }

    private final ChatClient chatClient;
    private final FichasService fichas;
    private final HerramientasCatalogo catalogo;
    private final HerramientasAlta altas;

    public AltaEncadenada(ChatClient.Builder builder, FichasService fichas,
            HerramientasCatalogo catalogo, HerramientasAlta altas) {
        this.chatClient = builder
            .defaultSystem(CLASIFICAR)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
        this.fichas = fichas;
        this.catalogo = catalogo;
        this.altas = altas;
    }

    /** Los cuatro pasos. */
    public Resultado procesar(String correo, String usuario) {
        if (!clasificar(correo).oferta()) {
            return new Resultado(Camino.no_es_oferta, null, null, null,
                "El correo no ofrece ningún producto");
        }
        return darDeAlta(correo, usuario);
    }

    /** Desde el segundo paso, para un texto que ya se sabe que pide un alta. */
    public Resultado darDeAlta(String correo, String usuario) {
        FichaProducto ficha;
        try {
            ficha = fichas.extraer(correo);
        } catch (ConstraintViolationException e) {
            return new Resultado(Camino.ficha_no_valida, null, null, null,
                e.getMessage());
        }
        List<Producto> iguales = catalogo.buscarPorNombre(ficha.nombre());
        if (!iguales.isEmpty()) {
            return new Resultado(Camino.ya_existe, ficha, null,
                iguales.getFirst(), "Ya está en el catálogo");
        }
        try {
            AltaPendiente alta = altas.proponerAlta(ficha,
                new ToolContext(Map.of(HerramientasAlta.USUARIO, usuario)));
            if (alta.estado() != AltaPendiente.Estado.pendiente) {
                return new Resultado(Camino.ya_resuelta, ficha, alta, null,
                    "Ya había un alta " + alta.estado() + " con ese nombre");
            }
            return new Resultado(Camino.alta_pendiente, ficha, alta, null,
                "Falta que una persona la confirme");
        } catch (IllegalArgumentException e) {
            return new Resultado(Camino.sin_precio, ficha, null, null,
                e.getMessage());
        }
    }

    Clasificacion clasificar(String correo) {
        return chatClient.prompt()
            .user(correo)
            .options(ChatOptions.builder().maxTokens(4000))
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "clasificar"))
            .call()
            .entity(Clasificacion.class);
    }
}
