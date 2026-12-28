#!/usr/bin/env python3
"""Registro de las peticiones del capítulo 5 a OpenRouter (no es código del
capítulo: lo usa ejecutar.sh para guardar lo que manda y recibe catalogo).

Escucha en 127.0.0.1:<puerto> y reenvía cada petición a https://openrouter.ai
con la misma ruta, el mismo cuerpo y la misma cabecera Authorization que trae
(o sin ella, si no la trae): catalogo ve las mismas respuestas que si hablara
con OpenRouter directamente, también los errores.

- Solo deja pasar los cuerpos cuyo "model" acabe en ":free":
  lo demás lo corta con 403 sin llegar a OpenRouter.
- Añade a <registro.jsonl> una línea por petición con la fecha, la ruta, el
  código HTTP, la duración, las cabeceras de límites, el cuerpo de la
  petición y el de la respuesta. Nunca guarda la cabecera Authorization, y
  quita del resto "user_id", cualquier "org_…", el nombre del espacio de
  trabajo (/workspaces/…) y la clave de OPENROUTER_API_KEY si apareciera.
- De un GET (la lista de modelos que lee ListaModelos, casi 1 MB) no guarda
  el cuerpo de la respuesta, solo su tamaño.

Uso: python3 registro.py <puerto> <registro.jsonl>
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DESTINO = "https://openrouter.ai"
CLAVE = os.environ.get("OPENROUTER_API_KEY", "")
PUERTO, REGISTRO = int(sys.argv[1]), sys.argv[2]
ORG = re.compile(r"org_[A-Za-z0-9]+")
ESPACIO = re.compile(r"/workspaces/[^/\"\s]+")
LIMITES = ("retry-after", "x-ratelimit-limit", "x-ratelimit-remaining",
           "x-ratelimit-reset")


def limpio(texto):
    try:
        datos = json.loads(texto)
        if isinstance(datos, dict):
            datos.pop("user_id", None)
        texto = json.dumps(datos, ensure_ascii=False)
    except ValueError:
        pass
    texto = ESPACIO.sub("/workspaces/…", ORG.sub("org_…", texto))
    return texto.replace(CLAVE, "…") if CLAVE else texto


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
        if cuerpo and not str(modelo or "").endswith(":free"):
            codigo, cab = 403, {}
            respuesta = json.dumps({"error": {"message":
                f"registro.py: {modelo!r} no es un modelo gratuito"}}).encode()
        else:
            peticion = urllib.request.Request(DESTINO + self.path, data=cuerpo,
                                              method=metodo, headers=cabeceras)
            try:
                with urllib.request.urlopen(peticion, timeout=300) as r:
                    codigo, respuesta, cab = r.status, r.read(), dict(r.headers)
            except urllib.error.HTTPError as e:
                codigo, respuesta, cab = e.code, e.read(), dict(e.headers)
        ms = int((time.time() - inicio) * 1000)
        if metodo == "GET":
            texto = f"({len(respuesta)} bytes, sin guardar)"
        else:
            texto = respuesta.decode("utf-8", "replace")
        try:
            cuerpo_json = json.loads(cuerpo) if cuerpo else None
        except ValueError:
            cuerpo_json = cuerpo.decode("utf-8", "replace")
        with open(REGISTRO, "a", encoding="utf-8") as f:
            f.write(json.dumps({
                "fecha": time.strftime("%Y-%m-%d %H:%M:%S %z"),
                "metodo": metodo, "ruta": self.path, "codigo": codigo, "ms": ms,
                "con_authorization": "Authorization" in cabeceras,
                "limites": {k.lower(): v for k, v in cab.items()
                            if k.lower() in LIMITES},
                "peticion": cuerpo_json,
                "respuesta": limpio(texto)}, ensure_ascii=False) + "\n")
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
