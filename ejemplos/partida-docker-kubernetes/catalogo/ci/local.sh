#!/bin/bash
# Los tres trabajos de .github/workflows/catalogo.yaml, en cuatro
# fases (el control y la firma, aparte), ejecutados a mano contra el registro local (localhost:5001) y el clúster
# de kind. Es lo que se ejecutó para escribir el capítulo «Integración y
# despliegue continuos» de Docker y Kubernetes para desarrolladores.
#
# Requisitos: el registro en marcha y alcanzable desde el nodo
# con los dos nombres (ver el capítulo), un kubeconfig del
# desplegador en ci/kubeconfig, la clave de firma en
# ci/cosign.key y las contraseñas en DB_PASSWORD y
# COSIGN_PASSWORD; syft, grype y cosign instalados.
set -euo pipefail
cd "$(dirname "$0")/.."

IMAGEN=localhost:5001/catalogo                              # como la ve tu máquina
IMAGEN_CLUSTER=${IMAGEN_CLUSTER:-registro:5000/catalogo}    # como la ve el clúster
SHA=$(git rev-parse --short HEAD)
export KUBECONFIG=ci/kubeconfig

echo "== pruebas"
./mvnw -q verify

echo "== imagen $IMAGEN:$SHA"
export SOURCE_DATE_EPOCH=$(git log -1 --pretty=%ct)
# --no-cache: el runner de GitHub empieza vacío; sin él, la
# caché local puede reutilizar una capa con otra fecha.
# unpack=false: el constructor por defecto de Docker no admite
# rewrite-timestamp con el desempaquetado que hace al publicar.
docker buildx build --no-cache \
  --platform linux/amd64,linux/arm64 \
  -t $IMAGEN:$SHA --provenance=false \
  --output type=image,push=true,rewrite-timestamp=true,unpack=false \
  --metadata-file ci/imagen.json .
DIGEST=$(jq -r '."containerimage.digest"' ci/imagen.json)
echo "digest: $DIGEST"

echo "== control de vulnerabilidades"
syft $IMAGEN@$DIGEST --platform linux/amd64 -o spdx-json=ci/sbom.spdx.json
grype sbom:ci/sbom.spdx.json --vex vex.json --fail-on high > ci/vulnerabilidades.txt

echo "== firma"
# Firma en el formato que lee el controlador de admisión del
# clúster; el SBOM, como atestación en el formato por defecto.
cosign sign --yes --key ci/cosign.key --new-bundle-format=false \
  --use-signing-config=false --tlog-upload=false $IMAGEN@$DIGEST
cosign attest --yes --key ci/cosign.key \
  --signing-config ci/sin-servicios.json \
  --type spdxjson --predicate ci/sbom.spdx.json $IMAGEN@$DIGEST

echo "== despliegue"
cosign verify --key ci/cosign.pub --insecure-ignore-tlog=true \
  $IMAGEN@$DIGEST > /dev/null
kubectl create secret generic catalogo-db -n catalogo-pro \
  --from-literal=password="$DB_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply --server-side -f -
helm upgrade --install catalogo chart -n catalogo-pro \
  -f chart/values-pro.yaml \
  --set image.repository=$IMAGEN_CLUSTER \
  --set image.digest=$DIGEST \
  --wait --timeout 5m
