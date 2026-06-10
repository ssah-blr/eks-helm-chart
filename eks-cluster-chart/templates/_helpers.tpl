{{/*
Crossplane deletion policy — Delete removes AWS resources when the Helm release
or ArgoCD Application is uninstalled and Kubernetes CRs are pruned.
Set to Orphan to keep AWS resources after uninstall.
*/}}
{{- define "eks-cluster-chart.deletionPolicy" -}}
{{- .Values.deletionPolicy | default "Delete" -}}
{{- end -}}

{{/*
Common AWS tags for cluster-scoped resources (EKS cluster, node groups, security
groups). EKS propagates node group tags to underlying EC2 instances.
*/}}
{{- define "eks-cluster-chart.awsTags" -}}
team: {{ .Values.team | quote }}
environment: {{ .Values.environment | quote }}
eksClusterName: {{ .Values.eksClusterName | quote }}
{{- end -}}
