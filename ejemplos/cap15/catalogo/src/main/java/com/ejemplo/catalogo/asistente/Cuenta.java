package com.ejemplo.catalogo.asistente;

import org.springframework.ai.chat.metadata.Usage;
import org.springframework.ai.chat.model.ChatResponse;

/**
 * Lo que cuesta una tarea en llamadas al modelo y en tokens. CuentaAdvisor
 * apunta cada llamada en la cuenta ligada al hilo con ScopedValue: quien
 * quiere saber lo que cuesta una tarea la ejecuta con
 * ScopedValue.where(Cuenta.ACTUAL, cuenta).
 */
public final class Cuenta {

    public static final ScopedValue<Cuenta> ACTUAL = ScopedValue.newInstance();

    /** Lo que lleva la cuenta en un momento dado. */
    public record Coste(int llamadas, long tokensEntrada, long tokensSalida) {

        public Coste mas(Coste otro) {
            return new Coste(llamadas + otro.llamadas,
                tokensEntrada + otro.tokensEntrada,
                tokensSalida + otro.tokensSalida);
        }
    }

    private int llamadas;
    private long entrada;
    private long salida;

    synchronized void anotar(ChatResponse respuesta) {
        llamadas++;
        if (respuesta == null) {
            return;
        }
        Usage uso = respuesta.getMetadata().getUsage();
        entrada += uso.getPromptTokens() == null ? 0 : uso.getPromptTokens();
        salida += uso.getCompletionTokens() == null
            ? 0 : uso.getCompletionTokens();
    }

    public synchronized Coste coste() {
        return new Coste(llamadas, entrada, salida);
    }
}
