package com.ejemplo.catalogo;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.resttestclient.autoconfigure.AutoConfigureRestTestClient;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.client.RestTestClient;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureRestTestClient
@Import(PostgresDePrueba.class)
class ProductoHttpTest {

    @MockitoBean
    ProductoRepository productos;

    @Autowired
    RestTestClient http;

    @Test
    void listaVacia() {
        http.get().uri("/productos").exchange()
                .expectStatus().isOk()
                .expectBody(String.class).isEqualTo("[]");
    }
}
