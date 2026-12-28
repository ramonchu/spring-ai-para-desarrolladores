package com.ejemplo.catalogo;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;

@SpringBootTest
@Import(PostgresDePrueba.class)
class CatalogoApplicationTests {

	@Test
	void contextLoads() {
	}

}
