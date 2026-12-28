#!/usr/bin/env python3
"""Registro de las peticiones del capítulo 17 a OpenRouter (no es código del
capítulo: lo usa ejecutar.sh para guardar lo que mandan y reciben las pruebas
de catalogo).

Escucha en 127.0.0.1:<puerto> y reenvía cada petición a https://openrouter.ai
con la misma ruta, el mismo cuerpo y la misma cabecera Authorization que trae
(o sin ella, si no la trae): las pruebas ven las mismas respuestas que si
hablaran con OpenRouter directamente, también los errores.

- Solo deja pasar los cuerpos cuyo "model" acabe en ":free" o sea
  exactamente uno de DE_PAGO, el modelo de embeddings del libro, el único de
  pago que se usa: lo demás lo corta con 403 sin llegar a OpenRouter.
- Añade a <registro.jsonl> una línea por petición con la fecha, el momento
  en que llegó (inicio, con milésimas, para saber cuántas iban a la vez),
  la ruta, el código HTTP, la duración, las cabeceras de límites, el cuerpo
  de la petición y el de la respuesta, con un cerrojo: las peticiones en
  paralelo no mezclan sus líneas. Nunca guarda la cabecera Authorization, y
  quita del resto "user_id", cualquier "org_…", el nombre del espacio de
  trabajo (/workspaces/…) y la clave de OPENROUTER_API_KEY si apareciera.
- Si OpenRouter no responde (la conexión se corta o pasan 300 s), contesta
  502 con el error en el cuerpo y lo guarda como las demás: el cliente lo
  ve como un error HTTP del proveedor y lo reintenta, si sus reintentos lo
  cubren, en lugar de un corte de la conexión sin rastro en el registro.
- De un GET (la lista de modelos que lee ListaModelos, casi 1 MB) no guarda
  el cuerpo de la respuesta, solo su tamaño.
- De una respuesta de /embeddings no guarda los vectores enteros (1.024
  números cada uno, en base64 si el cliente pide encoding_format base64,
  como el SDK de OpenAI): de cada uno, su posición, su dimensión y los
  cuatro primeros números.

Uso: python3 registro.py <puerto> <registro.jsonl>
"""
import base64
import http.client
import json
import os
import re
import struct
import sys
import threading
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DESTINO = "https://openrouter.ai"
CLAVE = os.environ.get("OPENROUTER_API_KEY", "")
PUERTO, REGISTRO = int(sys.argv[1]), sys.argv[2]
ORG = re.compile(r"org_[A-Za-z0-9]+")
ESPACIO = re.compile(r"/workspaces/[^/\"\s]+")
# Por su id exacto, no por prefijo.
DE_PAGO = {"intfloat/multilingual-e5-large"}
CERROJO = threading.Lock()
LIMITES = ("retry-after", "x-ratelimit-limit", "x-ratelimit-remaining",
           "x-ratelimit-reset")


def limpio(texto):
    try:
        datos = json.loads(texto)
        if isinstance(datos, dict):
            datos.pop("user_id", None)
            if isinstance(datos.get("data"), list):
                datos["data"] = [recortado(d) for d in datos["data"]]
        texto = json.dumps(datos, ensure_ascii=False)
    except ValueError:
        pass
    texto = ESPACIO.sub("/workspaces/…", ORG.sub("org_…", texto))
    return texto.replace(CLAVE, "…") if CLAVE else texto


def recortado(d):
    """El SDK pide los vectores en base64 (encoding_format): se decodifican
    a números de 32 bits, en el orden de bytes de la API (little-endian)."""
    if not isinstance(d, dict) or "embedding" not in d:
        return d
    v = d["embedding"]
    if isinstance(v, str):
        crudo = base64.b64decode(v)
        v = list(struct.unpack(f"<{len(crudo) // 4}f", crudo))
    return {"index": d.get("index"), "dimension": len(v),
            "primeros": [round(x, 8) for x in v[:4]]}


class Registro(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def _reenviar(self, metodo):
        largo = int(self.headers.get("Content-Length") or 0)
        cuerpo = self.rfile.read(largo) if largo else None
        modelo = None
        if cuerpo:
            try:
                modelo = json.loads(cuerpo).get("model")
            except ValueError:
                pass
        cabeceras = {"Content-Type": "application/json"}
        if self.headers.get("Authorization") is not None:
            cabeceras["Authorization"] = self.headers["Authorization"]
        inicio = time.time()
        llegada = (time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(inicio))
                   + f".{int(inicio * 1000) % 1000:03d}")
        if cuerpo and not (str(modelo or "").endswith(":free")
                           or modelo in DE_PAGO):
            codigo, cab = 403, {}
            respuesta = json.dumps({"error": {"message":
                f"registro.py: {modelo!r} es de pago y no está autorizado"}}).encode()
        else:
            peticion = urllib.request.Request(DESTINO + self.path, data=cuerpo,
                                              method=metodo, headers=cabeceras)
            try:
                with urllib.request.urlopen(peticion, timeout=300) as r:
                    codigo, respuesta, cab = r.status, r.read(), dict(r.headers)
            except urllib.error.HTTPError as e:
                codigo, respuesta, cab = e.code, e.read(), dict(e.headers)
            except (OSError, http.client.HTTPException) as e:
                # Sin respuesta de OpenRouter (conexión cortada, tiempo
                # agotado): un 502 que se ve en el registro, no un corte.
                codigo, cab = 502, {}
                respuesta = json.dumps({"error": {"message":
                    f"registro.py: sin respuesta de OpenRouter ({e!r})"}}).encode()
        ms = int((time.time() - inicio) * 1000)
        if metodo == "GET":
            texto = f"({len(respuesta)} bytes, sin guardar)"
        else:
            texto = respuesta.decode("utf-8", "replace")
        try:
            cuerpo_json = json.loads(cuerpo) if cuerpo else None
        except ValueError:
            cuerpo_json = cuerpo.decode("utf-8", "replace")
        linea = json.dumps({
            "fecha": time.strftime("%Y-%m-%d %H:%M:%S %z"),
            "inicio": llegada, "inicio_s": round(inicio, 3),
            "metodo": metodo, "ruta": self.path, "codigo": codigo, "ms": ms,
            "con_authorization": "Authorization" in cabeceras,
            "limites": {k.lower(): v for k, v in cab.items()
                        if k.lower() in LIMITES},
            "peticion": cuerpo_json,
            "respuesta": limpio(texto)}, ensure_ascii=False) + "\n"
        with CERROJO, open(REGISTRO, "a", encoding="utf-8") as f:
            f.write(linea)
        self.send_response(codigo)
        tipo = next((v for k, v in cab.items() if k.lower() == "content-type"),
                    "application/json")
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(respuesta)))
        for k, v in cab.items():
            if k.lower() in LIMITES:
                self.send_header(k, v)
        self.end_headers()
        self.wfile.write(respuesta)

    def do_POST(self):
        self._reenviar("POST")

    def do_GET(self):
        self._reenviar("GET")


ThreadingHTTPServer(("127.0.0.1", PUERTO), Registro).serve_forever()
