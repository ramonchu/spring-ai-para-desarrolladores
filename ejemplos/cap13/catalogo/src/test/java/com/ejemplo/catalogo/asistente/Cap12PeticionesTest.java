package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.TestInstance;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

import com.ejemplo.catalogo.PostgresDePrueba;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Las diez peticiones de peticiones.json con el modelo de configuración:
 * de cada una, las llamadas a herramientas que pidió y si entre ellas
 * está la esperada. Llama al modelo de chat: solo corre con
 * -Dgroups=modelo. El informe, en target/medida-peticiones.txt.
 */
@SpringBootTest
@Import(PostgresDePrueba.class)
@Tag("modelo")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class Cap12PeticionesTest {

    record Peticion(String peticion, String herramienta,
            Map<String, JsonNode> argumentos) {

        @Override
        public String toString() {
            return peticion;
        }
    }

    @Value("${asistente.documentos.carpeta}")
    String carpeta;
    @Value("${spring.ai.openai.chat.model}")
    String modelo;
    @Autowired
    PeticionesService servicio;
    @Autowired
    HerramientasCatalogo herramientas;

    List<Peticion> lista;
    final Map<Integer, List<String>> filas = new TreeMap<>();
    int aciertos;
    int sinLlamadas;
    int llamadas;

    /** Las peticiones, de peticiones.json: con PER_CLASS, sin static. */
    List<Peticion> peticiones() throws IOException {
        if (lista == null) {
            lista = JsonMapper.shared().readValue(
                Path.of(carpeta, "peticiones.json").toFile(),
                new TypeReference<List<Peticion>>() { });
        }
        return lista;
    }

    @ParameterizedTest
    @MethodSource("peticiones")
    void pideLaHerramientaEsperada(Peticion p) throws IOException {
        List<String> fila = new ArrayList<>();
        fila.add(p.peticion());
        fila.add("esperada: " + p.herramienta() + " "
            + JsonMapper.shared().writeValueAsString(p.argumentos()));
        filas.put(peticiones().indexOf(p) + 1, fila);
        RespuestaPeticion respuesta;
        try {
            respuesta = servicio.responder(p.peticion(), "lucia.ferrer");
        } catch (RuntimeException e) {
            fila.add("error: " + e.getClass().getSimpleName() + ": "
                + e.getMessage());
            throw e;
        }
        boolean acierta = false;
        for (RespuestaPeticion.Llamada l : respuesta.llamadas()) {
            fila.add("pedida: " + l.herramienta() + " " + l.argumentos());
            acierta |= acierta(p, l);
        }
        if (respuesta.llamadas().isEmpty()) {
            fila.add("pedida: ninguna");
            sinLlamadas++;
        }
        llamadas += respuesta.llamadas().size();
        aciertos += acierta ? 1 : 0;
        fila.add(acierta ? "acierta" : "falla");
        fila.add("respuesta: " + respuesta.texto().replace("\n", " "));

        assertThat(respuesta.texto()).isNotBlank();
    }

    /**
     * La llamada es la esperada si la herramienta tiene ese nombre y cada
     * argumento esperado coincide: un número, por su valor; un texto, sin
     * distinguir mayúsculas, con uno de los aceptados.
     */
    static boolean acierta(Peticion p, RespuestaPeticion.Llamada l) {
        if (!l.herramienta().equals(p.herramienta())) {
            return false;
        }
        for (var esperado : p.argumentos().entrySet()) {
            JsonNode valor = l.argumentos().get(esperado.getKey());
            if (valor == null) {
                return false;
            }
            JsonNode aceptado = esperado.getValue();
            if (aceptado.isNumber()) {
                if (!valor.isNumber()
                        || valor.asDouble() != aceptado.asDouble()) {
                    return false;
                }
            } else {
                String texto = valor.asString().toLowerCase(Locale.ROOT);
                boolean alguno = false;
                for (JsonNode a : aceptado) {
                    alguno |= a.asString().toLowerCase(Locale.ROOT)
                        .equals(texto);
                }
                if (!alguno) {
                    return false;
                }
            }
        }
        return true;
    }

    @AfterAll
    void guardar() throws IOException {
        List<String> lineas = new ArrayList<>();
        lineas.add("Medida de las diez peticiones, " + LocalDateTime.now()
            .format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm")));
        lineas.add("Modelo pedido: " + modelo);
        lineas.add("");
        lineas.add("Las herramientas y sus descripciones:");
        for (ToolCallback c : ToolCallbacks.from(herramientas)) {
            lineas.add("  " + c.getToolDefinition().name() + ": «"
                + c.getToolDefinition().description() + "»");
        }
        lineas.add("");
        lineas.add("Una petición acierta si entre sus llamadas a herramientas"
            + " está la esperada,");
        lineas.add("con los argumentos esperados: los números, por su valor,"
            + " y los textos, sin");
        lineas.add("distinguir mayúsculas, iguales a uno de los aceptados."
            + " Una llamada de más");
        lineas.add("no la hace fallar.");
        filas.forEach((n, fila) -> {
            lineas.add("");
            lineas.add(String.format("%2d. %s", n, fila.getFirst()));
            fila.subList(1, fila.size()).forEach(f -> lineas.add("    " + f));
        });
        lineas.add("");
        lineas.add("Aciertan: " + aciertos + " de " + filas.size());
        lineas.add("Sin llamar a ninguna herramienta: " + sinLlamadas);
        lineas.add("Llamadas a herramientas pedidas: " + llamadas);
        Path informe = Path.of("target", "medida-peticiones.txt");
        Files.createDirectories(informe.getParent());
        Files.write(informe, lineas);
        lineas.forEach(System.out::println);
    }
}
