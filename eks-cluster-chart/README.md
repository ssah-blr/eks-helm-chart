# eks-cluster-chart

Helm chart that renders **Crossplane managed resources** to provision an AWS EKS cluster and register it with Argo CD.

> **Note:** This chart is a candidate for its own Git repository. Today it lives under this monorepo and is invoked by `eks-application-chart/templates/eks-cluster-provision.yaml`.

## Invoked by

```text
eks-cluster-app-<cluster>  (eks-clusters-apps ApplicationSet)
  → eks-application-chart/templates/eks-cluster-provision.yaml
  → Argo CD Application: eks-cluster-chart-<cluster>
  → this chart (path: eks-cluster-chart)
```

Values are supplied via multi-source Helm:

- `values/values.yaml` — EKS version and addon version pins (`$values` ref)
- `files/eks-cluster-chart-values.yaml` — cluster shape, node groups, addons, access entries (`valuesObject`)

## Resources created

| Template | Crossplane / K8s resource |
|----------|---------------------------|
| `cluster.yaml` | EKS `Cluster` |
| `nodegroup.yaml` | EKS `NodeGroup`(s) |
| `addons.yaml` | EKS `Addon`(s) |
| `iam.yaml` | IAM roles and policy attachments |
| `security-groups.yaml` | EC2 security groups for control plane and nodes |
| `access-entries.yaml` | EKS access entries and policy associations |
| `argocd-cluster-secret.yaml` | Argo CD cluster registration `Secret` + `platform.ssah.io/*` labels |

## Cluster registration labels

`argocd-cluster-secret.yaml` stamps labels used by `eks-platform-apps`:

- `platform.ssah.io/ready-for-platform-apps=true` — gate for platform app deployment
- `platform.ssah.io/*-enabled` — app toggles from `apps.*` in cluster config
- Identity/network labels (`eks-cluster-name`, `region`, `vpc-id`, etc.)

## Local validation

```bash
helm lint eks-cluster-chart

helm template test eks-cluster-chart \
  -f ../eks-application-chart/values/values.yaml \
  --set eksClusterName=test-eks-aps1 \
  --set awsAccount=123456789012 \
  --set region=ap-south-1 \
  --set team=sre \
  --set environment=dev
```

In production, values are merged from `files/eks-cluster-chart-values.yaml` (via Argo CD `valuesObject`) and `values/values.yaml` (via `$values` ref).

## Deletion policy

`deletionPolicy` (default `Delete`) controls whether Crossplane removes AWS resources on uninstall. Set to `Orphan` in values to retain AWS resources.

When a cluster config file is removed from `eks-clusters-config/`, the parent `eks-cluster-chart-<cluster>` Argo CD Application carries the `resources-finalizers.argocd.argoproj.io` finalizer (see `eks-application-chart/templates/eks-cluster-provision.yaml`). Argo CD waits for all Crossplane CRs from this chart to be pruned before removing the Application; with `deletionPolicy: Delete`, the EKS cluster and related AWS resources are deleted in AWS.
