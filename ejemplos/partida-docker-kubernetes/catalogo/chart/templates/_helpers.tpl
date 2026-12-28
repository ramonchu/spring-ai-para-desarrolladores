{{/*
Referencia de la imagen: por digest si se ha dado uno,
por etiqueta si no.
*/}}
{{- define "catalogo.imagen" -}}
{{- if .Values.image.digest -}}
{{ .Values.image.repository }}@{{ .Values.image.digest }}
{{- else -}}
{{ .Values.image.repository }}:{{ .Values.image.tag }}
{{- end -}}
{{- end -}}
