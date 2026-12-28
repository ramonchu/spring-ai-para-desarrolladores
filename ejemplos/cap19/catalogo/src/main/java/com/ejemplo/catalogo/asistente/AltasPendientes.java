package com.ejemplo.catalogo.asistente;

import java.util.NoSuchElementException;
import java.util.Optional;
import java.util.UUID;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.ejemplo.catalogo.Producto;
import com.ejemplo.catalogo.ProductoRepository;

/**
 * La tabla alta_pendiente de V8. Guardar no toca producto; confirmar
 * crea el producto con el nombre y el precio de la ficha.
 */
@Service
public class AltasPendientes {

    private final JdbcClient jdbc;
    private final ProductoRepository productos;

    public AltasPendientes(JdbcClient jdbc, ProductoRepository productos) {
        this.jdbc = jdbc;
        this.productos = productos;
    }

    /**
     * Guarda la propuesta con ese identificador. Si ya hay una con el
     * mismo, no la cambia y devuelve la que había.
     */
    @Transactional
    public AltaPendiente guardar(UUID id, FichaProducto ficha,
            String solicitante) {
        jdbc.sql("""
                INSERT INTO alta_pendiente (id, nombre, precio, iva, unidades,
                    garantia_meses, solicitante)
                VALUES (:id, :nombre, :precio, :iva, :unidades, :garantia,
                    :solicitante)
                ON CONFLICT (id) DO NOTHING""")
            .param("id", id)
            .param("nombre", ficha.nombre())
            .param("precio", ficha.precio())
            .param("iva", ficha.iva() == null ? null : ficha.iva().name())
            .param("unidades", ficha.unidades())
            .param("garantia", ficha.garantiaMeses())
            .param("solicitante", solicitante)
            .update();
        return buscar(id).orElseThrow();
    }

    public Optional<AltaPendiente> buscar(UUID id) {
        return jdbc.sql("""
                SELECT id, nombre, precio, iva, unidades, garantia_meses,
                    solicitante, estado, producto_id
                FROM alta_pendiente WHERE id = :id""")
            .param("id", id)
            .query((fila, n) -> new AltaPendiente(
                fila.getObject("id", UUID.class),
                fila.getString("nombre"),
                fila.getDouble("precio"),
                fila.getString("iva") == null ? null
                    : FichaProducto.Iva.valueOf(fila.getString("iva")),
                fila.getObject("unidades", Integer.class),
                fila.getObject("garantia_meses", Integer.class),
                fila.getString("solicitante"),
                AltaPendiente.Estado.valueOf(fila.getString("estado")),
                fila.getObject("producto_id", Long.class)))
            .optional();
    }

    /** Crea el producto y deja el alta confirmada, con su id. */
    @Transactional
    public AltaPendiente confirmar(UUID id) {
        resolver(id, AltaPendiente.Estado.confirmada);
        AltaPendiente alta = buscar(id).orElseThrow();
        Producto creado = productos.save(
            new Producto(null, alta.nombre(), alta.precio()));
        jdbc.sql("UPDATE alta_pendiente SET producto_id = :producto"
                + " WHERE id = :id")
            .param("producto", creado.id())
            .param("id", id)
            .update();
        return buscar(id).orElseThrow();
    }

    /** Deja el alta rechazada: producto no cambia. */
    @Transactional
    public AltaPendiente rechazar(UUID id) {
        resolver(id, AltaPendiente.Estado.rechazada);
        return buscar(id).orElseThrow();
    }

    /**
     * Pasa el alta de pendiente al estado nuevo, en una sola orden: dos
     * confirmaciones a la vez no crean dos productos.
     */
    private void resolver(UUID id, AltaPendiente.Estado estado) {
        int cambiadas = jdbc.sql("""
                UPDATE alta_pendiente SET estado = :estado, resuelta = now()
                WHERE id = :id AND estado = 'pendiente'""")
            .param("estado", estado.name())
            .param("id", id)
            .update();
        if (cambiadas == 0) {
            AltaPendiente alta = buscar(id).orElseThrow(() ->
                new NoSuchElementException(
                    "No hay ningún alta pendiente con el id " + id));
            throw new IllegalStateException("El alta " + id
                + " ya está " + alta.estado());
        }
    }
}
