package com.ejemplo.catalogo.asistente;

import java.time.Duration;
import java.util.concurrent.Semaphore;
import java.util.concurrent.atomic.AtomicInteger;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClientRequest;
import org.springframework.ai.chat.client.ChatClientResponse;
import org.springframework.ai.chat.client.advisor.api.CallAdvisor;
import org.springframework.ai.chat.client.advisor.api.CallAdvisorChain;
import org.springframework.ai.chat.client.advisor.api.StreamAdvisor;
import org.springframework.ai.chat.client.advisor.api.StreamAdvisorChain;
import org.springframework.core.Ordered;

import reactor.core.publisher.Flux;

/**
 * El semáforo de las llamadas al modelo: cada llamada toma un permiso y lo
 * devuelve un minuto después de terminar, así que en un minuto cualquiera
 * no salen más llamadas que permisos. Los reintentos del SDK van dentro
 * de la llamada y no toman permiso. Una llamada sin permiso espera a que
 * vuelva uno. Vale para toda la aplicación, porque el límite del
 * proveedor es de la cuenta. Con 0 permisos no limita nada.
 * Una llamada por partes toma el permiso al empezar y empieza a devolverlo
 * cuando acaba el flujo, con la última parte o con un error.
 */
class LimitePorMinuto implements CallAdvisor, StreamAdvisor {

    static final int ORDEN = Ordered.LOWEST_PRECEDENCE - 800;

    private static final Logger log =
        LoggerFactory.getLogger(LimitePorMinuto.class);

    private final int porMinuto;
    private final Semaphore permisos;
    private final Duration ventana;
    private final AtomicInteger esperas = new AtomicInteger();

    LimitePorMinuto(int porMinuto) {
        this(porMinuto, Duration.ofMinutes(1));
    }

    LimitePorMinuto(int porMinuto, Duration ventana) {
        this.porMinuto = porMinuto;
        this.permisos = porMinuto > 0 ? new Semaphore(porMinuto, true) : null;
        this.ventana = ventana;
    }

    @Override
    public String getName() {
        return "LimitePorMinuto";
    }

    @Override
    public int getOrder() {
        return ORDEN;
    }

    @Override
    public ChatClientResponse adviseCall(ChatClientRequest llamada,
            CallAdvisorChain cadena) {
        tomar();
        try {
            return cadena.nextCall(llamada);
        } finally {
            devolver();
        }
    }

    @Override
    public Flux<ChatClientResponse> adviseStream(ChatClientRequest llamada,
            StreamAdvisorChain cadena) {
        tomar();
        return cadena.nextStream(llamada).doFinally(fin -> devolver());
    }

    private void tomar() {
        if (permisos != null && !permisos.tryAcquire()) {
            esperas.incrementAndGet();
            log.warn("Llamada al modelo en espera: los {} permisos del"
                + " minuto están tomados", porMinuto);
            permisos.acquireUninterruptibly();
        }
    }

    private void devolver() {
        if (permisos != null) {
            Thread.ofVirtual().start(this::devolverAlFinalDeLaVentana);
        }
    }

    int porMinuto() {
        return porMinuto;
    }

    /** Cuántas llamadas han tenido que esperar a que volviera un permiso. */
    int esperas() {
        return esperas.get();
    }

    private void devolverAlFinalDeLaVentana() {
        try {
            Thread.sleep(ventana);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } finally {
            permisos.release();
        }
    }
}
