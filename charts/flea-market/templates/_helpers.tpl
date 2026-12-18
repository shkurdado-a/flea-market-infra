{{/* Labels put on every object of the chart */}}
{{- define "flea-market.labels" -}}
app.kubernetes.io/part-of: flea-market
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{/* Backend image reference; fails early when the tag is missing */}}
{{- define "flea-market.backendImage" -}}
{{ .Values.backend.image.repository }}:{{ required "backend.image.tag is required" .Values.backend.image.tag }}
{{- end }}

{{- define "flea-market.frontendImage" -}}
{{ .Values.frontend.image.repository }}:{{ required "frontend.image.tag is required" .Values.frontend.image.tag }}
{{- end }}

{{/* Environment of every backend container: web, worker and migrations */}}
{{- define "flea-market.backendEnvFrom" -}}
- configMapRef:
    name: backend-config
- secretRef:
    name: {{ .Values.backend.existingSecret }}
{{- end }}

{{/* Pod settings shared by the backend workloads */}}
{{- define "flea-market.backendPodSecurity" -}}
# Without this, Kubernetes injects REDIS_PORT=tcp://... and DB_PORT=tcp://...
# for the services named redis and db, which collides with Laravel settings.
enableServiceLinks: false
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
{{- end }}
