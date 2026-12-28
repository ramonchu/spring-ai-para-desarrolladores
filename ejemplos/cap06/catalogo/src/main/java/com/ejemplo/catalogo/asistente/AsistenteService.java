package com.ejemplo.catalogo.asistente;

import java.util.Locale;
import java.util.Optional;

import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

@Service
public class AsistenteService {

    private static final Resource SISTEMA =
        new ClassPathResource("prompts/sistema.st");
    private static final Resource DESCRIBIR_PRODUCTO =
        new ClassPathResource("prompts/describir-producto.st");

    private final ChatClient chatClient;
    private final ProductoRepository productos;

    public AsistenteService(ChatClient.Builder builder,
            ProductoRepository productos) {
        this.chatClient = builder
            .defaultSystem(SISTEMA)
            .defaultAdvisors(new SimpleLoggerAdvisor())
            .build();
        this.productos = productos;
    }

    public String preguntar(String texto) {
        return chatClient.prompt()
            .user(texto)
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "pregunta"))
            .call()
            .content();
    }

    public Optional<Descripcion> describir(long id) {
        return productos.findById(id).map(this::describir);
    }

    private Descripcion describir(Producto producto) {
        ChatResponse respuesta = chatClient.prompt()
            .user(u -> u.text(DESCRIBIR_PRODUCTO)
                .param("nombre", producto.nombre())
                .param("precio", euros(producto.precio())))
            .options(ChatOptions.builder().maxTokens(2000))
            .advisors(a -> a.param(RegistroSalidasAdvisor.ETIQUETA,
                "descripcion"))
            .call()
            .chatResponse();
        return Descripcion.de(respuesta);
    }

    private static String euros(double precio) {
        return String.format(Locale.of("es", "ES"), "%.2f", precio);
    }
}
