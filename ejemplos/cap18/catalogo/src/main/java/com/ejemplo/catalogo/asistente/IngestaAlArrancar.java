package com.ejemplo.catalogo.asistente;

import java.io.IOException;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnBooleanProperty;
import org.springframework.stereotype.Component;

/** Con asistente.ingesta.al-arrancar=true, la ingesta al arrancar. */
@Component
@ConditionalOnBooleanProperty("asistente.ingesta.al-arrancar")
public class IngestaAlArrancar implements ApplicationRunner {

    private static final Logger log =
        LoggerFactory.getLogger(IngestaAlArrancar.class);

    private final Ingesta ingesta;

    public IngestaAlArrancar(Ingesta ingesta) {
        this.ingesta = ingesta;
    }

    @Override
    public void run(ApplicationArguments args) throws IOException {
        Ingesta.Resultado resultado = ingesta.ingerir();
        log.info("Ingesta al arrancar: {} documentos, {} fragmentos",
            resultado.documentos(), resultado.fragmentos());
    }
}
