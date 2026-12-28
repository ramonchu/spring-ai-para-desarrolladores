-- Las altas que propone el modelo y espera una persona: la ficha del
-- correo, quién la pidió y en qué quedó. producto no cambia: solo
-- recibe el nombre y el precio de las confirmadas.

CREATE TABLE alta_pendiente (
    id             UUID PRIMARY KEY,
    nombre         VARCHAR(100)     NOT NULL,
    precio         DOUBLE PRECISION NOT NULL,
    iva            VARCHAR(10),
    unidades       INTEGER,
    garantia_meses INTEGER,
    solicitante    VARCHAR(100),
    estado         VARCHAR(10)      NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'confirmada', 'rechazada')),
    producto_id    BIGINT REFERENCES producto (id),
    creada         TIMESTAMPTZ      NOT NULL DEFAULT now(),
    resuelta       TIMESTAMPTZ
);
