# helm-any-resource-chart

Generic Helm chart that renders a list of arbitrary Kubernetes (or CRD) manifests from `values.resources`.

> **Note:** This chart is a candidate for its own Git repository.

## Used by

| Caller | Purpose |
|--------|---------|
| `eks-application-chart/templates/crossplane.yaml` | Crossplane `Provider` and `ProviderConfig` CRs |
| `eks-application-chart/templates/argocd-cluster-roles.yaml` | RBAC for provider-kubernetes |
| `eks-application-chart/templates/aws-lb-controller-pod-identity.yaml` | Crossplane IAM + Pod Identity resources |

## Values

```yaml
resources: []
  # - apiVersion: ...
  #   kind: ...
  #   metadata: ...
  #   spec: ...
```

Manifests are typically loaded from `eks-application-chart/files/*-values.yaml` via `common.getFileValues` and passed as `valuesObject.resources`.

## Validation

```bash
helm lint helm-any-resource-chart
```
