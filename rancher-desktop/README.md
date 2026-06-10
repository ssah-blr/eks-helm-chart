# Rancher Desktop (Management Cluster)

Configuration for platform apps installed on the **local Rancher Desktop Kubernetes cluster** (the management cluster).

## Purpose

This directory is read by the `rancher-local` ApplicationSet (`templates/rancher-local.yaml`). Each `*.yaml` file here creates one Argo CD Application:

```text
rancher-desktop/local.yaml
  → rancher-local-app-in-cluster
  → eks-application-chart (destination: in-cluster)
```

The management cluster runs **Crossplane** and **Argo CD self-management** only. Workload platform apps (metrics-server, Prometheus, KEDA, etc.) are deployed to **EKS clusters** via `eks-platform-apps`, not from this directory.

## Configuration

### `local.yaml`

```yaml
enabled: true

apps:
  crossplaneAwsControlPlane:
    enabled: true
  argocdBootstrap:
    enabled: true
```

| App | Purpose |
|-----|---------|
| `crossplaneAwsControlPlane` | Installs Crossplane, AWS providers, and `ProviderConfig` on the management cluster |
| `argocdBootstrap` | Self-manages Argo CD (`argocd-in-cluster`) and mounts `argocd/aws-secret` for EKS token auth |

All other `apps.*` keys default to `false` if omitted (`templates/_helpers.tpl` uses `dig`).

## Prerequisites

Before syncing `rancher-local-app-in-cluster`:

1. Rancher Desktop cluster is running (`kubectl get nodes`)
2. Argo CD installed via argo-helm chart (see root [README](../README.md))
3. This Git repo registered in Argo CD
4. AWS secrets created in `crossplane-system` and `argocd` namespaces
5. Root bootstrap chart installed: `helm install bootstrap .`

## Sync

```bash
argocd app sync rancher-local-app-in-cluster
```

Verify:

```bash
kubectl get pods -n crossplane-system
kubectl get providers
kubectl get applications -n argocd | grep argocd-in-cluster
```

## Adding another management-cluster config

Create a new file, e.g. `rancher-desktop/staging.yaml`. The ApplicationSet generates `rancher-local-app-<clustername>` (defaults to `in-cluster` when `clustername` is not set).
