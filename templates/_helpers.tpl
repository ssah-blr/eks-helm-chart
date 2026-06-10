{{- define "chart.name" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "common.labels" -}}
app.kubernetes.io/managed-by: {{ .Release.Service | quote }}
helm.sh/chart: {{ include "chart.name" . | quote }}
{{- with .Values.global.labels }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{- define "common.annotations" -}}
{{- with .Values.global.annotations }}
{{- toYaml . }}
{{- end }}
{{- end -}}

{{/*
Generate ApplicationSet list elements from rancher-desktop config files
*/}}
{{- define "common.clusterElements" -}}
{{- range $path, $_ := .Files.Glob "rancher-desktop/*.yaml" }}
{{- $cfg := $.Files.Get $path | fromYaml }}
{{- if or (not (hasKey $cfg "enabled")) $cfg.enabled }}
- clustername: {{ $cfg.clustername | default "in-cluster" | quote }}
  eksClusterName: {{ $cfg.eksClusterName | default "" | quote }}
  awsAccount: {{ $cfg.awsAccount | default "" | quote }}
  vpcId: {{ dig "network" "vpcId" "" $cfg | quote }}
  privateSubnets: {{ dig "network" "privateSubnets" list $cfg | toJson | quote }}
  team: {{ $cfg.team | default "" | quote }}
  environment: {{ $cfg.environment | default "local" | quote }}

  pythonAppEnabled: {{ dig "apps" "pythonApp" "enabled" false $cfg }}
  metricsServerEnabled: {{ dig "apps" "metricsServer" "enabled" false $cfg }}
  kyvernoPoliciesEnabled: {{ dig "apps" "kyvernoPolicies" "enabled" false $cfg }}
  kedaEnabled: {{ dig "apps" "keda" "enabled" false $cfg }}
  prometheusEnabled: {{ dig "apps" "prometheus" "enabled" false $cfg }}
  createEksClusterEnabled: {{ dig "apps" "createEksCluster" "enabled" false $cfg }}
  crossplaneAwsControlPlaneEnabled: {{ dig "apps" "crossplaneAwsControlPlane" "enabled" false $cfg }}
  karpenterEnabled: {{ dig "apps" "karpenter" "enabled" false $cfg }}
  externalDnsEnabled: {{ dig "apps" "externalDns" "enabled" false $cfg }}
  awsLoadBalancerControllerEnabled: {{ dig "apps" "awsLoadBalancerController" "enabled" false $cfg }}
  argocdBootstrapEnabled: {{ dig "apps" "argocdBootstrap" "enabled" false $cfg }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
Generate ApplicationSet list elements from eks-clusters-config files
*/}}
{{- define "common.eksElements" -}}
{{- range $path, $_ := .Files.Glob "eks-clusters-config/*.yaml" }}
{{- $cfg := $.Files.Get $path | fromYaml }}
{{- if or (not (hasKey $cfg "enabled")) $cfg.enabled }}
- eksClusterName: {{ $cfg.eksClusterName | quote }}
  clusterName: {{ $cfg.clusterName | default $cfg.eksClusterName | quote }}
  createEksClusterEnabled: {{ $cfg.createEksCluster | default false }}
  awsAccount: {{ $cfg.awsAccount | quote }}
  region: {{ $cfg.region | quote }}
  vpcId: {{ dig "network" "vpcId" "" $cfg | quote }}
  privateSubnets: {{ dig "network" "privateSubnets" list $cfg | toJson | quote }}
  team: {{ $cfg.team | quote }}
  environment: {{ $cfg.environment | quote }}

  pythonAppEnabled: {{ dig "apps" "pythonApp" "enabled" false $cfg }}
  metricsServerEnabled: {{ dig "apps" "metricsServer" "enabled" false $cfg }}
  kyvernoPoliciesEnabled: {{ dig "apps" "kyvernoPolicies" "enabled" false $cfg }}
  kedaEnabled: {{ dig "apps" "keda" "enabled" false $cfg }}
  prometheusEnabled: {{ dig "apps" "prometheus" "enabled" false $cfg }}
  crossplaneAwsControlPlaneEnabled: {{ dig "apps" "crossplaneAwsControlPlane" "enabled" false $cfg }}
  karpenterEnabled: {{ dig "apps" "karpenter" "enabled" false $cfg }}
  externalDnsEnabled: {{ dig "apps" "externalDns" "enabled" false $cfg }}
  awsLoadBalancerControllerEnabled: {{ dig "apps" "awsLoadBalancerController" "enabled" false $cfg }}
  argocdBootstrapEnabled: {{ dig "apps" "argocdBootstrap" "enabled" false $cfg }}
{{- end }}
{{- end }}
{{- end -}}
