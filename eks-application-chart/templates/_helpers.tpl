{{/*
Generic helper to load, render, and return YAML from a file.
*/}}
{{- define "common.getFileValues" -}}
{{- $ctx := .context -}}
{{- $path := .path | default "" -}}

{{- if not $path -}}
{{- fail "common.getFileValues: path is required" -}}
{{- end -}}

{{- $raw := $ctx.Files.Get $path | default "" -}}
{{- if not $raw -}}
{{- fail (printf "common.getFileValues: file not found: %s" $path) -}}
{{- end -}}

{{- tpl $raw $ctx -}}
{{- end -}}

{{/*
Workload app gate: render only when not in cluster-provision phase and apps.{key} is enabled.
During createEksCluster phase, apps.* from cluster config still flow to the cluster secret
labels but workload Application templates stay suppressed.
*/}}
{{- define "eks-application-chart.appEnabled" -}}
{{- $root := .root -}}
{{- $key := .key -}}
{{- if and (not $root.Values.createEksCluster.enabled) (dig $key "enabled" false $root.Values.apps) -}}
true
{{- end -}}
{{- end -}}

{{/*
Retry policy for workload apps — allows time for EKS cluster and node group to become ready.
*/}}
{{- define "eks-application-chart.workloadRetry" -}}
retry:
  limit: 10
  backoff:
    duration: 30s
    factor: 2
    maxDuration: 15m
{{- end -}}
