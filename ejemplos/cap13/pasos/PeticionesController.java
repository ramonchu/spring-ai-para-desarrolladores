package com.ejemplo.catalogo.asistente;

import org.springframework.ai.tool.execution.ToolExecutionException;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class PeticionesController {

    private final PeticionesService peticiones;

    public PeticionesController(PeticionesService peticiones) {
        this.peticiones = peticiones;
    }

    /**
     * Quién pregunta va en la cabecera X-Usuario: lo pone quien llama, y
     * el modelo no lo escribe ni lo puede cambiar.
     */
    @PostMapping(path = "/asistente/peticiones",
        consumes = MediaType.TEXT_PLAIN_VALUE)
    public RespuestaPeticion responder(
            @RequestHeader("X-Usuario") String usuario,
            @RequestBody String peticion) {
        return peticiones.responder(peticion, usuario);
    }

    @ExceptionHandler(MissingRequestHeaderException.class)
    ProblemDetail sinUsuario(MissingRequestHeaderException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_REQUEST, "Falta la cabecera " + e.getHeaderName()
                + " con quién pregunta");
        problema.setTitle("La petición no dice quién pregunta");
        return problema;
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

    /** Con una petición que pasa un límite de spring.ai.tools.limits. */
    @ExceptionHandler(LimiteDeLlamadas.class)
    ProblemDetail limite(LimiteDeLlamadas e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_GATEWAY, e.getMessage());
        problema.setTitle("La petición pasa el límite de llamadas a"
            + " herramientas");
        problema.setProperty("llamadas", e.llamadas());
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
