package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;

import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.web.servlet.assertj.MockMvcTester;

import com.ejemplo.catalogo.PostgresDePrueba;

/**
 * Lo que el despliegue deja a la configuración, sin red: la clave leída
 * de un fichero con configtree:, como la del secreto de Compose en
 * /run/secrets/, y una salud que no llama al modelo. ModeloFalso cuenta
 * las llamadas; el PostgreSQL es el de Testcontainers.
 */
@SpringBootTest(properties =
    "spring.config.import=configtree:target/cap19/secretos/")
@AutoConfigureMockMvc
@Import({PostgresDePrueba.class, Cap19Test.ConModeloFalso.class})
class Cap19Test {

    static final Path SECRETOS = Path.of("target", "cap19", "secretos");
    static final String CLAVE = "sk-or-v1-falsa-de-cap19test";
    static final ModeloFalso MODELO = new ModeloFalso("Sin uso.");

    // El fichero, antes de que arranque la aplicación, con el salto de
    // línea final que deja echo.
    static {
        try {
            Files.createDirectories(SECRETOS);
            Files.writeString(SECRETOS.resolve("OPENROUTER_API_KEY"),
                CLAVE + "\n");
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class ConModeloFalso {

        @Bean
        @Primary
        ChatModel modeloFalso() {
            return MODELO;
        }
    }

    @Autowired
    MockMvcTester mvc;
    @Value("${spring.ai.openai.api-key}")
    String clave;

    @Test
    void laClaveSaleDelFicheroSinElSaltoDeLinea() {
        assertThat(System.getenv("OPENROUTER_API_KEY")).isNull();
        assertThat(clave).isEqualTo(CLAVE);
    }

    @Test
    void laSaludNoLlamaAlModelo() {
        int antes = MODELO.llamadas();
        for (String ruta : new String[] {"/actuator/health",
                "/actuator/health/liveness", "/actuator/health/readiness"}) {
            assertThat(mvc.get().uri(ruta)).hasStatusOk()
                .bodyJson().extractingPath("$.status").isEqualTo("UP");
        }
        assertThat(MODELO.llamadas()).isEqualTo(antes);
    }

    @Test
    void actuatorNoPublicaEnvNiConfigprops() {
        assertThat(mvc.get().uri("/actuator/env")).hasStatus(404);
        assertThat(mvc.get().uri("/actuator/configprops")).hasStatus(404);
        assertThat(mvc.get().uri("/actuator")).hasStatusOk()
            .bodyJson().extractingPath("$._links").asMap()
            .doesNotContainKeys("env", "configprops")
            .containsKeys("health", "metrics");
    }
}
