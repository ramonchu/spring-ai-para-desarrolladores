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

import tools.jackson.core.JacksonException;

@RestController
public class PeticionesController {

    private final EnrutadorPeticiones enrutador;

    public PeticionesController(EnrutadorPeticiones enrutador) {
        this.enrutador = enrutador;
    }

    /**
     * Quién pregunta va en la cabecera X-Usuario: lo pone quien llama, y
     * el modelo no lo escribe ni lo puede cambiar. La petición se enruta: cada
     * cosa que pide va a su camino.
     */
    @PostMapping(path = "/asistente/peticiones",
        consumes = MediaType.TEXT_PLAIN_VALUE)
    public RespuestaEnrutada responder(
            @RequestHeader("X-Usuario") String usuario,
            @RequestBody String peticion) {
        return enrutador.atender(peticion, usuario);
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

    /** Con una reclamación cuya respuesta cita lo que no se recuperó (9). */
    @ExceptionHandler(CitaNoRecuperada.class)
    ProblemDetail citaNoRecuperada(CitaNoRecuperada e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_GATEWAY, e.getMessage());
        problema.setTitle("La respuesta cita un fragmento no recuperado");
        problema.setProperty("cita", e.cita());
        return problema;
    }

    /** Con una salida estructurada que no tiene la forma pedida. */
    @ExceptionHandler(JacksonException.class)
    ProblemDetail noEsLaFormaPedida(JacksonException e) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_GATEWAY, e.getOriginalMessage());
        problema.setTitle("La respuesta del modelo no tiene la forma pedida");
        return problema;
    }
}
