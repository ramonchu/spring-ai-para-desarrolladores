package com.ejemplo.catalogo.asistente;

/**
 * Tres formas de comparar dos vectores del mismo modelo de embeddings.
 * Con el coseno y L2, cuanto menor, más se parecen; con el producto
 * interno, cuanto mayor.
 */
public final class Distancias {

    private Distancias() {
    }

    /** 0 si apuntan en la misma dirección, 1 si son perpendiculares y 2
     *  si apuntan en direcciones opuestas. */
    public static double coseno(float[] a, float[] b) {
        comprobar(a, b);
        double producto = 0, normaA = 0, normaB = 0;
        for (int i = 0; i < a.length; i++) {
            producto += (double) a[i] * b[i];
            normaA += (double) a[i] * a[i];
            normaB += (double) b[i] * b[i];
        }
        return 1 - producto / (Math.sqrt(normaA) * Math.sqrt(normaB));
    }

    public static double productoInterno(float[] a, float[] b) {
        comprobar(a, b);
        double producto = 0;
        for (int i = 0; i < a.length; i++) {
            producto += (double) a[i] * b[i];
        }
        return producto;
    }

    /** La distancia en línea recta entre las puntas de los dos vectores. */
    public static double l2(float[] a, float[] b) {
        comprobar(a, b);
        double suma = 0;
        for (int i = 0; i < a.length; i++) {
            double diferencia = (double) a[i] - b[i];
            suma += diferencia * diferencia;
        }
        return Math.sqrt(suma);
    }

    public static double norma(float[] v) {
        return Math.sqrt(productoInterno(v, v));
    }

    private static void comprobar(float[] a, float[] b) {
        if (a.length != b.length) {
            throw new IllegalArgumentException("Dimensiones distintas: "
                + a.length + " y " + b.length);
        }
    }
}
