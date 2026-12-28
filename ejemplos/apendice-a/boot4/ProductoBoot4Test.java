package com.ejemplo.catalogo;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.assertj.MockMvcTester;

@SpringBootTest
@AutoConfigureMockMvc
@Import(PostgresDePrueba.class)
class ProductoBoot4Test {

    @MockitoBean
    ProductoRepository productos;

    @Autowired
    MockMvcTester mvc;

    @Test
    void listaVacia() {
        assertThat(mvc.get().uri("/productos"))
                .hasStatusOk()
                .hasBodyTextEqualTo("[]");
    }
}
