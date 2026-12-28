package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.util.FileSystemUtils;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.openai.errors.OpenAIIoException;
import com.openai.errors.RateLimitException;
import com.openai.errors.UnauthorizedException;

import jakarta.validation.Validator;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest(properties = {
    "spring.ai.openai.api-key=" + ProveedorFalso.CLAVE,
    "spring.ai.openai.chat.model=" + ProveedorFalso.MODELO,
    "spring.ai.openai.timeout=1s"})
@Import(PostgresDePrueba.class)
class Cap05Test {

    static final ProveedorFalso proveedor = arrancar();
    static final Path salidas = carpetaTemporal();

    static ProveedorFalso arrancar() {
        try {
            return new ProveedorFalso(0, false);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    static Path carpetaTemporal() {
        try {
            return Files.createTempDirectory("salidas");
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    @DynamicPropertySource
    static void direccionBase(DynamicPropertyRegistry propiedades) {
        propiedades.add("spring.ai.openai.base-url", proveedor::url);
        propiedades.add("asistente.registro-salidas.carpeta",
            salidas::toString);
    }

    @AfterAll
    static void parar() {
        proveedor.parar();
        FileSystemUtils.deleteRecursively(salidas.toFile());
    }

    @Autowired
    AsistenteService asistente;

    @Autowired
    Validator validator;

    @BeforeEach
    void vaciarSalidas() throws IOException {
        FileSystemUtils.deleteRecursively(salidas);
    }

    static List<JsonNode> leer(Path carpeta) throws IOException {
        if (!Files.exists(carpeta)) {
            return List.of();
        }
        try (var ficheros = Files.walk(carpeta)) {
            return ficheros.filter(f -> f.toString().endsWith(".json"))
                .sorted()
                .map(f -> JsonMapper.shared().readTree(f))
                .toList();
        }
    }

    @Test
    void un429SeReintenta() {
        proveedor.responder("429", "200");

        assertThat(asistente.preguntar("Hola"))
            .isEqualTo(ProveedorFalso.RESPUESTA);
        assertThat(proveedor.respuestas()).containsExactly("429", "200");
    }

    @Test
    void dosReintentosSonTresPeticiones() {
        proveedor.responder("429");

        assertThatThrownBy(() -> asistente.preguntar("Hola"))
            .isInstanceOf(RateLimitException.class);
        assertThat(proveedor.respuestas())
            .containsExactly("429", "429", "429");
    }

    @Test
    void elTiempoAgotadoTambienSeReintenta() throws IOException {
        proveedor.responder("lento:2");

        assertThatThrownBy(() -> asistente.preguntar("Hola"))
            .isInstanceOf(OpenAIIoException.class);
        assertThat(proveedor.respuestas()).hasSize(3);
        assertThat(leer(salidas)).singleElement()
            .satisfies(s -> assertThat(s.get("error").asString())
                .startsWith(OpenAIIoException.class.getName()));
    }

    @Test
    void un401NoSeReintenta() {
        proveedor.responder("401");

        assertThatThrownBy(() -> asistente.preguntar("Hola"))
            .isInstanceOf(UnauthorizedException.class);
        assertThat(proveedor.respuestas()).containsExactly("401");
    }

    @Test
    void unaLlamadaConUnReintentoEsUnaSalida() throws IOException {
        proveedor.responder("429", "200");

        asistente.preguntar("¿Tenéis webcams?");

        List<JsonNode> guardadas = leer(salidas);
        assertThat(guardadas).hasSize(1);
        JsonNode salida = guardadas.getFirst();
        assertThat(salida.get("etiqueta").asString()).isEqualTo("pregunta");
        assertThat(salida.get("modeloServido").asString())
            .isEqualTo(ProveedorFalso.MODELO);
        assertThat(salida.get("identificadorFechado").asString())
            .isEqualTo("proveedor-falso/modelo-de-prueba-20261224");
        assertThat(salida.get("hashPrompt").asString()).startsWith("sha256:");
        assertThat(salida.get("opciones").get("seed").asInt()).isEqualTo(42);
        assertThat(salida.get("respuesta").asString())
            .isEqualTo(ProveedorFalso.RESPUESTA);
        assertThat(salida.toString())
            .contains("¿Tenéis webcams?")
            .doesNotContain(ProveedorFalso.CLAVE);
    }

    @Test
    void cadaRepeticionDeLaValidacionEsUnaSalida(@TempDir Path carpeta)
            throws IOException {
        var reloj = Clock.fixed(Instant.parse("2026-12-24T11:00:00Z"),
            ZoneId.of("Europe/Madrid"));
        var registro = new RegistroSalidasAdvisor(carpeta,
            modelo -> Optional.of("modelo-falso-20261224"), reloj);
        var modelo = new ModeloFalso(Cap04Test.FICHA.substring(0, 60));
        var fichas = new FichasService(
            ChatClient.builder(modelo).defaultAdvisors(registro), validator);

        assertThatThrownBy(() -> fichas.extraer(Cap04Test.CORREO))
            .isInstanceOf(JacksonException.class);

        List<JsonNode> guardadas = leer(carpeta.resolve("2026-12-24"));
        assertThat(guardadas).hasSize(modelo.llamadas()).hasSize(3);
        assertThat(guardadas).allSatisfy(s -> {
            assertThat(s.get("etiqueta").asString()).isEqualTo("ficha");
            assertThat(s.get("formato").asString()).contains("JSON");
        });
        assertThat(guardadas).filteredOn(s -> s.get("mensajes").get(1)
                .get("texto").asString()
                .contains("Output JSON validation failed"))
            .hasSize(2);
    }
}
