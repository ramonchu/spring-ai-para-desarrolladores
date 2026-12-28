# Correos de proveedor

Diez correos de proveedores a la persona de compras de la tienda, para
el capítulo 4 (`POST /asistente/fichas`). Son **inventados** para el libro:
las personas, las empresas, los productos, los precios y los datos de
contacto no existen (las direcciones usan el dominio reservado
`.example`, y el DNI 00000000T es el de ejemplo, sin titular). Puedes
usarlos, copiarlos y cambiarlos libremente.

`esperadas.json` guarda la ficha de cada correo, escrita por un modelo
de lenguaje y sin que ninguna persona la haya revisado: lo que el
correo dice, con `null` en lo que no dice. El precio va tal como lo da
el correo, con `iva` para saber si lo lleva. Un regalo a «0 €» (el 08)
no es un precio de compra: su ficha lleva `precio` a `null`, y
`FichaProducto` no admite un precio de 0.
