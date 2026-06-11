# EKS Cluster Configuration

Per-cluster definitions consumed by the `eks-clusters-apps` ApplicationSet (`templates/eks-clusters-apps.yaml`).

Each file represents one EKS workload cluster. Teams use this layer for **EKS development**, **application development**, and **platform experimentation** — create a cluster when you need it, delete the file when you are done, and avoid paying for idle environments. All changes are GitOps-driven: commit, push, and Argo CD reconciles.

## Prerequisites (per cluster)

Before enabling a cluster file:

- **VPC and subnets** already exist in AWS (this chart does not create networking)
- **IAM user `admin`** exists in the target AWS account with `AdministratorAccess`
- **AWS CLI** configured with that user's access keys (`aws configure`)
- **Root `values.yaml`** updated with your current `publicAccessCidr` (restricts EKS API public access)

## File layout

One YAML file per cluster, e.g. `test-eks-aps1.yaml`:

```yaml
enabled: true                    # Set false to exclude from ApplicationSet (does not delete a running cluster)

eksClusterName: test-eks-aps1
clusterName: test-eks-aps1
awsAccount: "123456789012"
region: ap-south-1

createEksCluster: true           # Required for Crossplane provisioning flow

network:
  vpcId: vpc-xxxxxxxx
  privateSubnets:
    - subnet-xxxxxxxx
    - subnet-yyyyyyyy
    - subnet-zzzzzzzz

team: sre
environment: dev

apps:
  metricsServer:
    enabled: true
  kyvernoPolicies:
    enabled: true
  prometheus:
    enabled: true
  awsLoadBalancerController:
    enabled: true
  # ... other apps default to false if omitted
```

## What you configure here vs defaults

| In cluster config | Elsewhere (defaults) |
|-------------------|----------------------|
| Identity (`eksClusterName`, `awsAccount`, `region`) | — |
| Network (`vpcId`, `privateSubnets`) | — |
| App toggles (`apps.*`) | — |
| EKS version, addon versions | `eks-application-chart/values/values.yaml` |
| Node groups, access entries, addons list | `eks-application-chart/files/eks-cluster-chart-values.yaml` |
| Helm chart versions (KEDA, Prometheus, etc.) | `eks-application-chart/values/values.yaml` |

## GitOps flow

```text
enabled: true in eks-clusters-config/<cluster>.yaml
        │
        ▼
eks-clusters-apps ApplicationSet
        │
        ▼
eks-cluster-app-<name>          (phase 1: provision)
        │
        ├── eks-cluster-chart     Crossplane → EKS, node groups, addons
        └── argocd-cluster-secret  registers cluster + stamps platform.ssah.io/* labels
        │
        ▼
eks-platform-apps ApplicationSet  (phase 2: platform apps)
        │
        ▼
eks-platform-app-<name>         → workload apps on the EKS cluster
```

## Cluster deletion

To fully tear down a cluster, **delete its config file** from `eks-clusters-config/` (or remove it from git) and sync Argo CD. Do not rely on `enabled: false` alone — that only stops future provisioning; it does not delete an existing EKS cluster.

### Delete flow

```text
Delete eks-clusters-config/<cluster>.yaml → commit & sync
        │
        ▼
eks-clusters-apps drops eks-cluster-app-<name>
        │  (finalizer: resources-finalizers.argocd.argoproj.io)
        ▼
eks-cluster-chart-<name> Application pruned
        │  (finalizer: resources-finalizers.argocd.argoproj.io)
        ▼
Crossplane CRs deleted (deletionPolicy: Delete)
        │
        ├── EKS cluster, node groups, IAM roles, security groups removed in AWS
        └── Argo CD cluster secret removed
                │
                ▼
eks-platform-apps drops eks-platform-app-<name>
        │  (finalizer: resources-finalizers.argocd.argoproj.io)
        ▼
Platform app Applications pruned from the EKS cluster
```

Finalizers are configured on:

- `templates/eks-clusters-apps.yaml` — generated `eks-cluster-app-*` Applications
- `eks-application-chart/templates/eks-cluster-provision.yaml` — `eks-cluster-chart-*` Application
- `templates/eks-platform-apps.yaml` — generated `eks-platform-app-*` Applications

ApplicationSets also use `preserveResourcesOnDeletion: false` and automated sync with `prune: true`, so removed config files do not leave orphaned Applications.

### Monitor teardown

```bash
kubectl get applications -n argocd | grep <eksClusterName>
kubectl get cluster.eks.aws.upbound.io -n crossplane-system
kubectl get managed
```

An Application stuck in `Deleting` usually means a finalizer is waiting for Crossplane or a child Application to finish pruning. Check the Application events and Crossplane managed resource status.

EKS cluster deletion in AWS typically takes **5–15 minutes** after Crossplane CRs are removed.

### Cost-saving tips

- **Need a cluster today?** Set `enabled: true`, commit, and sync — provisioning starts automatically.
- **Done for the week?** Delete the config file and sync — the cluster and node groups are torn down, so EC2 and EKS charges stop.
- **Planning ahead?** Keep the file in git with `enabled: false` as a template; flip to `true` when the team is ready to provision again.
- **Per-app savings:** Disable optional platform apps (`apps.prometheus.enabled: false`, etc.) in the cluster config to reduce resource usage on clusters that stay up.

---

| Key | Application |
|-----|-------------|
| `metricsServer` | Kubernetes metrics-server |
| `kyvernoPolicies` | Kyverno + policy chart |
| `keda` | KEDA autoscaler |
| `prometheus` | kube-prometheus-stack |
| `karpenter` | Karpenter |
| `awsLoadBalancerController` | AWS Load Balancer Controller (+ Pod Identity via Crossplane) |
| `externalDns` | External DNS |
| `pythonApp` | Sample app (external chart) |
| `argocdBootstrap` | Argo CD on EKS (usually `false`; management Argo CD is on Rancher Desktop) |
| `crossplaneAwsControlPlane` | Crossplane on EKS (usually `false`; Crossplane runs on management cluster) |

## Multi-region example

This repo includes `test-eks-aps1` (ap-south-1) and `test-eks-aps2` (ap-south-2). Each file sets its own `region`, VPC, subnets, and app toggles independently.

The example files use **redacted** AWS identifiers (`1915******56`, `vpc-0f51af68a****3197`, etc.) for public sharing. Copy a file and substitute your real `awsAccount`, `vpcId`, and `privateSubnets` before enabling a cluster.
