package com.ejemplo.catalogo.asistente;

import org.springframework.ai.tool.execution.ToolExecutionException;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class PeticionesController {

    private final PeticionesService peticiones;

    public PeticionesController(PeticionesService peticiones) {
        this.peticiones = peticiones;
    }

    @PostMapping(path = "/asistente/peticiones",
        consumes = MediaType.TEXT_PLAIN_VALUE)
    public RespuestaPeticion responder(@RequestBody String peticion) {
        return peticiones.responder(peticion);
    }

    /** Con spring.ai.tools.throw-exception-on-error=true. */
    @ExceptionHandler(ToolExecutionException.class)
    ProblemDetail herramientaFallida(ToolExecutionException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.INTERNAL_SERVER_ERROR, e.getMessage());
        problema.setTitle("Ha fallado la herramienta "
            + e.getToolDefinition().name());
        return problema;
    }

    /** Con una herramienta marcada @Tool(requiresConfirmation = true). */
    @ExceptionHandler(ConfirmacionPendiente.class)
    ProblemDetail confirmacionPendiente(ConfirmacionPendiente e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.CONFLICT, e.getMessage());
        problema.setTitle("La petición espera una confirmación");
        problema.setProperty("esperan", e.esperan());
        problema.setProperty("llamadas", e.llamadas());
        return problema;
    }
}
