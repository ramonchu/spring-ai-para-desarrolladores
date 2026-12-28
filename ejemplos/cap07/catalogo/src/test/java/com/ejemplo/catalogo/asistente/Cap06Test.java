package com.ejemplo.catalogo.asistente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;

import org.junit.jupiter.api.Test;

class Cap06Test {

    static final float[] ESTE = {1, 0};
    static final float[] NORTE = {0, 1};
    static final float[] OESTE = {-1, 0};

    @Test
    void elCosenoMideLaDireccion() {
        assertThat(Distancias.coseno(ESTE, ESTE)).isCloseTo(0, within(1e-9));
        assertThat(Distancias.coseno(ESTE, NORTE)).isCloseTo(1, within(1e-9));
        assertThat(Distancias.coseno(ESTE, OESTE)).isCloseTo(2, within(1e-9));
    }

    @Test
    void elCosenoNoDependeDeLaLongitud() {
        float[] esteLargo = {5, 0};

        assertThat(Distancias.coseno(ESTE, esteLargo))
            .isCloseTo(0, within(1e-9));
        assertThat(Distancias.l2(ESTE, esteLargo)).isCloseTo(4, within(1e-9));
    }

    @Test
    void conNorma1ElProductoInternoEsUnoMenosElCoseno() {
        float[] a = {0.6f, 0.8f};
        float[] b = {0.8f, 0.6f};

        assertThat(Distancias.norma(a)).isCloseTo(1, within(1e-6));
        assertThat(Distancias.productoInterno(a, b))
            .isCloseTo(1 - Distancias.coseno(a, b), within(1e-6));
    }

    @Test
    void l2EsLaDistanciaEnLineaRecta() {
        float[] origen = {0, 0};
        float[] punto = {3, 4};

        assertThat(Distancias.l2(origen, punto)).isCloseTo(5, within(1e-9));
    }

    @Test
    void vectoresDeDosModelosNoSeComparan() {
        float[] deOtroModelo = new float[1536];
        float[] delLibro = new float[1024];

        assertThatThrownBy(() -> Distancias.coseno(deOtroModelo, delLibro))
            .isInstanceOf(IllegalArgumentException.class)
            .hasMessage("Dimensiones distintas: 1536 y 1024");
    }
}
