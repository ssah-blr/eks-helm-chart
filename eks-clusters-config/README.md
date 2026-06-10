# EKS Cluster Configuration

Per-cluster definitions consumed by the `eks-clusters-apps` ApplicationSet (`templates/eks-clusters-apps.yaml`).

## Prerequisites (per cluster)

Before enabling a cluster file:

- **VPC and subnets** already exist in AWS (this chart does not create networking)
- **IAM user `admin`** exists in the target AWS account with `AdministratorAccess`
- **AWS CLI** configured with that user's access keys (`aws configure`)
- **Root `values.yaml`** updated with your current `publicAccessCidr` (restricts EKS API public access)

## File layout

One YAML file per cluster, e.g. `test-eks-aps1.yaml`:

```yaml
enabled: true                    # Set false to disable without deleting the file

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

Set `enabled: false` to stop provisioning without removing the file. To fully tear down, you may also need to delete Crossplane managed resources and sync with prune.

## App toggles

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
