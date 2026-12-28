package com.ejemplo.catalogo.asistente;

import java.time.Duration;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import com.fasterxml.jackson.annotation.JsonProperty;

/**
 * El identificador fechado de cada modelo, de la lista que sirve el
 * proveedor en GET {dirección base}/models. La lee una vez, la primera
 * que se le pide un modelo.
 */
public class ListaModelos {

    private static final Logger log =
        LoggerFactory.getLogger(ListaModelos.class);

    private final RestClient cliente;
    private Map<String, String> fechados;

    public ListaModelos(String direccionBase) {
        var peticiones = new SimpleClientHttpRequestFactory();
        peticiones.setConnectTimeout(Duration.ofSeconds(5));
        peticiones.setReadTimeout(Duration.ofSeconds(20));
        this.cliente = RestClient.builder()
            .baseUrl(direccionBase)
            .requestFactory(peticiones)
            .build();
    }

    public synchronized Optional<String> fechado(String modelo) {
        if (fechados == null) {
            fechados = leer();
        }
        return Optional.ofNullable(fechados.get(modelo));
    }

    private Map<String, String> leer() {
        Map<String, String> leidos = new HashMap<>();
        try {
            Lista lista = cliente.get().uri("/models")
                .retrieve().body(Lista.class);
            if (lista != null && lista.data() != null) {
                for (Modelo m : lista.data()) {
                    if (m.canonicalSlug() != null) {
                        leidos.put(m.id(), m.canonicalSlug());
                    }
                }
            }
        } catch (RestClientException e) {
            log.warn("Sin la lista de modelos: {}", e.getMessage());
        }
        return leidos;
    }

    record Lista(List<Modelo> data) {
    }

    record Modelo(String id,
            @JsonProperty("canonical_slug") String canonicalSlug) {
    }
}
