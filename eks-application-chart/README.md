# eks-application-chart

Helm chart that renders **Argo CD Application** manifests for platform components. It is the orchestration layer between the root bootstrap chart and downstream Helm charts (external) or in-repo charts (`eks-cluster-chart`, `helm-any-resource-chart`).

> **Note:** This chart is a candidate for its own Git repository.

## How it is deployed

| Source | Application | Destination |
|--------|-------------|-------------|
| `rancher-desktop/local.yaml` | `rancher-local-app-in-cluster` | Management cluster (in-cluster) |
| `eks-clusters-config/*.yaml` | `eks-cluster-app-<cluster>` | Management cluster (provisions EKS) |
| EKS cluster secret labels | `eks-platform-app-<cluster>` | Management cluster (renders child apps → EKS) |

## Directory layout

```text
eks-application-chart/
├── Chart.yaml
├── values.yaml              # Scaffolding (repoURL, apps toggles, cluster identity)
├── values/
│   └── values.yaml          # Version pins ONLY (EKS, addons, Helm chart revisions)
├── files/                   # Templated Helm values / Crossplane manifests
│   ├── eks-cluster-chart-values.yaml
│   ├── crossplane-*.yaml
│   ├── argocd-*.yaml
│   ├── *-values.yaml        # Per workload app (keda, prometheus, etc.)
│   └── aws-lb-controller-iam-policy.json
└── templates/               # Argo CD Application CRs
    ├── eks-cluster-provision.yaml
    ├── crossplane.yaml
    ├── argocd-bootstrap.yaml
    └── <app>.yaml
```

## Values split

| File | Contents |
|------|----------|
| `values.yaml` | Runtime scaffolding filled by ApplicationSets: `clusterName`, `network`, `apps` toggles, `repoURL`, `region`, `publicAccessCidr` |
| `values/values.yaml` | **Single source for versions**: `eks.version`, `eks.addonVersions`, `keda.charttargetRevision`, `prometheus.charttargetRevision`, Crossplane tags, provider list |
| `files/*.yaml` | App configuration (resources, IAM, node groups, Argo CD settings). Loaded via `common.getFileValues` into `valuesObject` |

Bump EKS or Helm chart versions in **`values/values.yaml` only**.

## Templates

### Management cluster (Rancher Desktop)

| Template | App name | Sync wave |
|----------|----------|-----------|
| `crossplane.yaml` | `crossplane-aws-controlplane` | -90 |
| `argocd-cluster-roles.yaml` | `argocd-cluster-roles` | -87 |
| `argocd-bootstrap.yaml` | `argocd-in-cluster` | (chart default) |

### EKS provisioning (management cluster)

| Template | App name | Notes |
|----------|----------|-------|
| `eks-cluster-provision.yaml` | `eks-cluster-chart-<cluster>` | Multi-source Helm → `eks-cluster-chart` |

### Workload apps (remote EKS cluster)

Rendered only when `apps.<name>.enabled` is true **and** `createEksCluster` is false (platform phase):

| Template | App |
|----------|-----|
| `metrics-server.yaml` | `metrics-server-<cluster>` |
| `kyverno-policies.yaml` | `kyverno-policies-<cluster>` |
| `keda.yaml` | `keda-<cluster>` |
| `prometheus.yaml` | `prometheus-<cluster>` |
| `karpenter.yaml` | `karpenter-<cluster>` |
| `external-dns.yaml` | `external-dns-<cluster>` |
| `aws-lb-controller-pod-identity.yaml` | `aws-lb-controller-pod-identity-<cluster>` (Crossplane on mgmt cluster) |
| `aws-load-balancer-controller.yaml` | `aws-lb-controller-<cluster>` |
| `python-app.yaml` | `python-app-<cluster>` |

## `appEnabled` helper

Workload templates use `eks-application-chart.appEnabled`:

- During **cluster provision** (`createEksCluster.enabled: true`), workload apps are **suppressed** even if `apps.*` is true in cluster config.
- App toggles still flow to the Argo CD cluster secret labels for the later **platform** phase.

## Validation

```bash
helm lint eks-application-chart

helm template test eks-application-chart \
  -f values.yaml \
  -f values/values.yaml \
  --set clusterName=test-eks-aps1 \
  --set repoURL=https://github.com/example/repo.git \
  --set targetRevision=main \
  --set 'apps.metricsServer.enabled=true'
```

## Related docs

- [IAM permissions](../docs/iam-permissions.md)
- [Cluster config](../eks-clusters-config/README.md)
- [eks-cluster-chart](../eks-cluster-chart/README.md)
