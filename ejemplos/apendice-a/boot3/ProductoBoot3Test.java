package com.ejemplo.catalogo;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.testcontainers.containers.PostgreSQLContainer;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
class ProductoBoot3Test {

    static PostgreSQLContainer<?> postgres =
            new PostgreSQLContainer<>("postgres:18");

    @MockBean
    ProductoRepository productos;

    @Autowired
    TestRestTemplate http;

    @Test
    void listaVacia() {
        assertThat(http.getForObject("/productos", String.class))
                .isEqualTo("[]");
    }
}
