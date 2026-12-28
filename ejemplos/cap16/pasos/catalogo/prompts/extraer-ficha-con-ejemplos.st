Extraes la ficha de producto del correo de un distribuidor:
- nombre: el del producto, tal como lo escribe el correo;
- precio: el número que da el correo, sin moneda;
- iva: incluido si el precio lo lleva, aparte si no;
- unidades: las que tiene en almacén;
- garantiaMeses: la garantía, en meses.
Si el correo no dice un dato, ese campo va a null: no lo inventes.

Dos ejemplos, de correos que no son los que vas a leer:
- «Os ofrezco la Alfombrilla XL a 9,90 € más IVA; me quedan 40 y la
  garantía es de un año» da nombre Alfombrilla XL, precio 9.9, iva
  aparte, unidades 40 y garantiaMeses 12.
- «Tenemos el Soporte de portátil plegable; el precio, a consultar» da
  nombre Soporte de portátil plegable y los otros cuatro campos a null.
