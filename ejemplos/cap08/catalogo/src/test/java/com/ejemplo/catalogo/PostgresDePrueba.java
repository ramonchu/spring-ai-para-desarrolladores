package com.ejemplo.catalogo;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.context.annotation.Bean;
import org.testcontainers.postgresql.PostgreSQLContainer;
import org.testcontainers.utility.DockerImageName;

/**
 * El PostgreSQL de las pruebas: la imagen de compose-desarrollo.yaml,
 * por su huella, en un contenedor que arranca Testcontainers.
 */
@TestConfiguration(proxyBeanMethods = false)
public class PostgresDePrueba {

    static final String IMAGEN = "pgvector/pgvector:1.0.0-pg18@sha256:"
        + "63e9cea029fb69c2afb405eadc3e39e40d0619028d7745d203c04fd3352d3f2d";

    @Bean
    @ServiceConnection
    PostgreSQLContainer postgres() {
        return new PostgreSQLContainer(DockerImageName.parse(IMAGEN)
            .asCompatibleSubstituteFor("postgres"));
    }
}
