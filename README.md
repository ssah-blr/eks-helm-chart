# EKS Helm Platform

GitOps-based platform for provisioning and bootstrapping AWS EKS clusters from a local Rancher Desktop management cluster.

Repository: [github.com/ssah-blr/eks-helm-chart](https://github.com/ssah-blr/eks-helm-chart)

---

# Overview

Install the **root bootstrap Helm chart** on Rancher Desktop. It creates Argo CD ApplicationSets that:

1. Install **Crossplane** and **Argo CD self-management** on the management cluster
2. **Provision EKS clusters** in AWS via Crossplane (`eks-clusters-config/`)
3. **Register** each EKS cluster with Argo CD
4. **Deploy platform apps** (metrics-server, Prometheus, Kyverno, etc.) to each EKS cluster

The Rancher Desktop Kubernetes cluster is the **management cluster**. EKS clusters are **workload clusters**.

## Use cases

This platform is well suited for:

- **EKS development** — spin up isolated clusters to test Kubernetes versions, addons, and platform changes without touching shared environments.
- **EKS application development** — give application teams a dedicated cluster with the same platform stack (metrics-server, ingress, policies, etc.) they will see in higher environments.
- **EKS platform management** — manage cluster shape, addons, and platform apps declaratively in Git; changes flow through Argo CD with audit history and repeatable rollouts.

Everything follows **GitOps**: cluster definitions, platform toggles, and app versions live in this repository. Argo CD reconciles desired state automatically after each commit.

### Create and destroy on demand

Each cluster is a file under `eks-clusters-config/`. Adding a file provisions a cluster; removing it tears the cluster down (see [Cluster deletion](#cluster-deletion)). That gives teams flexibility to **create and destroy clusters as needed** instead of keeping long-lived dev environments running 24/7.

### Cost-conscious workflows

Development teams can **reduce AWS spend** by only running clusters when they are actively needed:

| Goal | Action |
|------|--------|
| Start a dev cluster | Add or enable a cluster config (`enabled: true`) and sync |
| Stop paying for a cluster | Delete the cluster config file and sync — EKS and node groups are removed in AWS |
| Keep a config but pause new provisioning | Set `enabled: false` — does not delete an already-running cluster |

Typical pattern: provision a cluster for a sprint or feature branch, run integration tests, then delete the config when work is done. Platform engineers use the same flow to validate chart or Crossplane changes on throwaway clusters.

---

# Documentation

| Path | Description |
|------|-------------|
| [rancher-desktop/README.md](rancher-desktop/README.md) | Management cluster apps (Crossplane, Argo CD bootstrap) |
| [eks-clusters-config/README.md](eks-clusters-config/README.md) | Per-cluster AWS/EKS and app toggle definitions |
| [eks-application-chart/README.md](eks-application-chart/README.md) | Argo CD Application orchestration chart |
| [eks-cluster-chart/README.md](eks-cluster-chart/README.md) | Crossplane EKS provisioning chart |
| [helm-any-resource-chart/README.md](helm-any-resource-chart/README.md) | Generic manifest renderer |
| [docs/iam-permissions.md](docs/iam-permissions.md) | IAM requirements for addons |
| [AGENTS.md](AGENTS.md) | AI / contributor context |

---

# Architecture

```text
MacBook Pro
└── Rancher Desktop (management cluster)
    ├── Argo CD
    ├── Crossplane + AWS providers
    │
    ├── rancher-local-app-in-cluster     ← rancher-desktop/local.yaml
    │     └── Crossplane, argocd-in-cluster
    │
    ├── eks-cluster-app-<cluster>        ← eks-clusters-config/*.yaml
    │     └── eks-cluster-chart (Crossplane → EKS, IAM, addons)
    │     └── Argo CD cluster secret (platform.ssah.io/* labels)
    │
    └── eks-platform-app-<cluster>       ← triggered by cluster secret labels
          └── metrics-server, prometheus, kyverno, ALB controller, …

AWS Account(s)
└── EKS workload clusters (test-eks-aps1, test-eks-aps2, …)
```

**Two-phase deployment:** `eks-clusters-apps` provisions and registers the cluster first. `eks-platform-apps` installs workload apps only after the cluster secret has `platform.ssah.io/ready-for-platform-apps=true`.

---

# Repository Structure

```text
.
├── Chart.yaml / values.yaml       # Root bootstrap chart (ApplicationSets)
├── templates/
│   ├── bootstrap-app.yaml         # Watches this repo → renders ApplicationSets
│   ├── rancher-local.yaml         # Management cluster apps
│   ├── eks-clusters-apps.yaml     # EKS provisioning
│   └── eks-platform-apps.yaml     # Workload platform apps on EKS
│
├── rancher-desktop/local.yaml     # Crossplane + Argo CD on Rancher Desktop
├── eks-clusters-config/*.yaml     # Per-EKS-cluster config (VPC, apps)
│
├── eks-application-chart/         # Argo CD Application manifests (→ own repo)
├── eks-cluster-chart/             # Crossplane EKS resources (→ own repo)
├── helm-any-resource-chart/       # Generic CR renderer (→ own repo)
│
└── docs/iam-permissions.md
```

> The three sub-charts (`eks-application-chart`, `eks-cluster-chart`, `helm-any-resource-chart`) are candidates to move into dedicated repositories. Today they are referenced by path within this monorepo.

---

# Root Chart Values

Edit `values.yaml` at the repository root before `helm install bootstrap .`:

```yaml
# Your public IP (/32) — only this CIDR can reach the EKS API endpoint
publicAccessCidr: "x.x.x.x/32"

region: ap-south-1   # Management cluster region (Argo CD AWS auth)

applications:
  repoURL: https://github.com/ssah-blr/eks-helm-chart.git
  targetRevision: main
```

Update `publicAccessCidr` when your IP changes. EKS clusters are publicly reachable by default but restricted to this CIDR.

Helm chart and EKS version pins live in `eks-application-chart/values/values.yaml` — not in per-cluster config files.

---

# Prerequisites

## MacBook Pro

Install:

- Rancher Desktop
- kubectl
- Helm
- AWS CLI
- Git

Verify:

```bash
kubectl version --client
helm version
aws --version
```

---

## Rancher Desktop

A local Rancher Desktop cluster must already exist.

Verify:

```bash
kubectl get nodes
```

Example:

```text
NAME              STATUS   ROLES
rancher-desktop   Ready    control-plane
```

---

## AWS

### IAM User

Create an IAM user `admin` with the `AdministratorAccess` policy attached and
generate its access keys:

```bash
aws iam create-user --user-name admin

aws iam attach-user-policy \
  --user-name admin \
  --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

aws iam create-access-key --user-name admin
```

These credentials are used to:

- Provision AWS resources (EKS clusters, node groups, IAM roles, security
  groups, etc.) via Crossplane.
- Authenticate Argo CD to the EKS clusters — the IAM user ARN is added to the
  cluster `accessEntries` in the cluster config
  (`eks-clusters-config/<cluster>.yaml`), granting it Kubernetes access.

### AWS CLI

Configure AWS CLI with the `admin` user access keys:

```bash
aws configure
```

Verify:

```bash
aws configure list

aws sts get-caller-identity
```

---

# Install ArgoCD

Install the initial Argo CD with the argo-helm chart so the GitOps-managed
`argocd-in-cluster` Application (rendered by `rancher-local`) can adopt and
self-manage it later. Use the same release name (`argocd`) and chart version
as `argocdBootstrap.charttargetRevision`:

```bash
helm repo add argo https://argoproj.github.io/argo-helm

helm install argocd argo/argo-cd \
  --namespace argocd \
  --create-namespace \
  --version 7.8.5
```

Verify:

```bash
kubectl get pods -n argocd
```

> **Note:** Avoid the upstream `install.yaml` manifests for the management
> cluster. Their Deployment selectors differ from the argo-helm chart, and
> selectors are immutable — the bootstrap Application would fail to adopt
> Argo CD without recreating the workloads.

---

# Access ArgoCD

Port forward:

```bash
kubectl port-forward svc/argocd-server \
  -n argocd \
  8080:443
```

Open:

```text
https://localhost:8080
```

Retrieve admin password:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
-o jsonpath="{.data.password}" | base64 --decode
```

---

# Add Repository to ArgoCD

ArgoCD must be able to pull this repository before bootstrap can begin.

## Create a GitHub Personal Access Token

1. Open GitHub → **Settings** → **Developer settings** → **Personal access tokens** → **Fine-grained tokens** (or classic tokens).
2. Generate a new token with read access to this repository
   (`Contents: Read-only` for fine-grained, or `repo` scope for classic).
3. Copy the token. It is shown only once.

## Option A — ArgoCD UI

1. Login to the ArgoCD UI (`https://localhost:8080`).
2. Go to **Settings** → **Repositories** → **Connect Repo**.
3. Fill in:
   - **Connection method**: `VIA HTTPS`
   - **Type**: `git`
   - **Repository URL**: `https://github.com/<your-org>/<your-repo>.git`
   - **Username**: your GitHub username
   - **Password**: the Personal Access Token
4. Click **Connect** and verify the connection status is `Successful`.

## Option B — ArgoCD CLI

```bash
argocd login localhost:8080 --username admin --insecure

argocd repo add https://github.com/<your-org>/<your-repo>.git \
  --username <github-username> \
  --password <github-personal-access-token>
```

Verify:

```bash
argocd repo list
```

---

# Configure AWS Credentials

Verify AWS credentials:

```bash
aws configure list
```

Create Crossplane AWS secret:

```bash
kubectl create secret generic aws-secret \
  --namespace crossplane-system \
  --from-file=credentials=$HOME/.aws/credentials
```

Create ArgoCD AWS secret:

```bash
kubectl create secret generic aws-secret \
  --namespace argocd \
  --from-file=credentials=$HOME/.aws/credentials
```

Verify:

```bash
kubectl get secret aws-secret -n crossplane-system

kubectl get secret aws-secret -n argocd
```

## Argo CD AWS Auth

Argo CD needs the `argocd/aws-secret` mounted into `argocd-server` and
`argocd-application-controller` so `argocd-k8s-auth` can generate EKS tokens
for clusters registered with `awsAuthConfig`.

This is managed declaratively: `rancher-desktop/local.yaml` enables
`argocdBootstrap`, which renders the `argocd-in-cluster` Application from
`eks-application-chart/templates/argocd-bootstrap.yaml`. Helm values in
`eks-application-chart/files/argocd-values.yaml` mount the secret and set
AWS env vars (defaults: `aws-secret`, region from root `values.yaml`).

---

# Bootstrap Flow

```text
1. Start Rancher Desktop

2. Install ArgoCD

3. Add Git Repository to ArgoCD

4. Create AWS Secrets

5. Deploy Root Bootstrap Chart

6. Install Crossplane

7. Install AWS Provider

8. Provision EKS Clusters

9. Register EKS Clusters

10. Install Platform Applications
```

---

# Quick Start (Fresh Cluster)

Use these steps end to end on a fresh (or reset) Rancher Desktop cluster.

## 1. Verify the cluster is up

```bash
kubectl config use-context rancher-desktop

kubectl get nodes
```

## 2. Install ArgoCD via the argo-helm chart

Do not use the upstream `install.yaml` — the bootstrap Application must adopt
this release later (see [Install ArgoCD](#install-argocd)):

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

helm install argocd argo/argo-cd \
  --namespace argocd \
  --create-namespace \
  --version 7.8.5
```

## 3. Create the AWS credential secrets

Uses the `admin` IAM user credentials configured with `aws configure`:

```bash
kubectl create namespace crossplane-system

kubectl create secret generic aws-secret \
  --namespace crossplane-system \
  --from-file=credentials=$HOME/.aws/credentials

kubectl create secret generic aws-secret \
  --namespace argocd \
  --from-file=credentials=$HOME/.aws/credentials
```

## 4. Access ArgoCD and add this repository

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443

kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 --decode
```

Open `https://localhost:8080`, login as `admin`, and register this repository
with a GitHub Personal Access Token
(see [Add Repository to ArgoCD](#add-repository-to-argocd)).

## 5. Install the root bootstrap chart

```bash
helm install bootstrap .
```

## 6. Sync the local management apps

Installs Crossplane, the AWS provider, and the self-managed
`argocd-in-cluster` Application with AWS auth:

```bash
argocd login localhost:8080 --username admin --insecure

argocd app sync rancher-local-app-in-cluster
```

Wait for Crossplane to become ready:

```bash
kubectl get pods -n crossplane-system

kubectl get providers
```

## 7. Enable an EKS cluster

Set `enabled: true` in a cluster config
(for example `eks-clusters-config/test-eks-aps1.yaml`), then commit and
push.

ArgoCD then automatically:

1. Creates `eks-cluster-app-<eksClusterName>` and provisions the EKS cluster
   via Crossplane (~10–15 minutes).
2. Registers the cluster with ArgoCD via the cluster registration secret.
3. Creates `eks-platform-app-<eksClusterName>` and installs the platform
   applications on the new cluster.

Monitor progress:

```bash
kubectl get applications -n argocd

kubectl get managed
```

---

# Rancher Desktop Local Apps

See [rancher-desktop/README.md](rancher-desktop/README.md).

`rancher-desktop/local.yaml` enables **Crossplane** and **Argo CD bootstrap** on the management cluster only. Workload apps are not installed here.

```bash
argocd app sync rancher-local-app-in-cluster
```

---

# Cluster Configuration

See [eks-clusters-config/README.md](eks-clusters-config/README.md).

Each file under `eks-clusters-config/` defines:

- Cluster identity (`eksClusterName`, `awsAccount`, `region`)
- Existing VPC and private subnets (must be created in AWS beforehand)
- `team`, `environment` tags
- Per-cluster **app toggles** (`apps.metricsServer.enabled`, etc.)

**Defaults** (node groups, EKS addons, access entries, Helm chart versions) are **not** in cluster config — they live in `eks-application-chart/files/` and `eks-application-chart/values/values.yaml`.

### Provisioning flow

| Step | ApplicationSet | Argo CD Application |
|------|------------------|---------------------|
| 1 | `eks-clusters-apps` | `eks-cluster-app-<name>` → Crossplane provisions EKS |
| 2 | `eks-platform-apps` | `eks-platform-app-<name>` → installs apps on EKS |

`eks-platform-apps` discovers clusters via Argo CD cluster secrets labeled `platform.ssah.io/ready-for-platform-apps=true`. App toggles are read from `platform.ssah.io/*-enabled` labels stamped during cluster registration.

Requires `createEksCluster: true` and `enabled: true` in the cluster config file.

### Cluster deletion

Deleting a file from `eks-clusters-config/` (or setting `enabled: false` and removing it from the generator) triggers a **cascading GitOps teardown**. Argo CD resource finalizers ensure child resources are pruned before parent Applications are removed:

| Application | Finalizer | What it waits for |
|-------------|-----------|-------------------|
| `eks-cluster-app-<name>` | `resources-finalizers.argocd.argoproj.io` | Nested `eks-cluster-chart-*` Application |
| `eks-cluster-chart-<name>` | `resources-finalizers.argocd.argoproj.io` | Crossplane managed resources (EKS, node groups, IAM, SGs, cluster secret) |
| `eks-platform-app-<name>` | `resources-finalizers.argocd.argoproj.io` | Platform app Applications on the EKS cluster |

Crossplane resources use `deletionPolicy: Delete` (default), so the EKS cluster and related AWS resources are removed after the Crossplane CRs are pruned.

```text
Delete eks-clusters-config/<cluster>.yaml → commit & sync
        │
        ▼
eks-cluster-app-<name> deleted (finalizer holds until children gone)
        │
        ▼
eks-cluster-chart-<name> pruned → Crossplane CRs deleted
        │
        ├── EKS cluster, node groups, IAM, security groups removed in AWS
        └── Argo CD cluster secret removed
                │
                ▼
        eks-platform-app-<name> deleted → platform apps pruned from EKS
```

**`enabled: false` vs delete:** Setting `enabled: false` stops the ApplicationSet from generating the Application but does **not** remove an already-provisioned cluster. To tear down AWS resources, **delete the config file** and sync.

EKS deletion can take several minutes. Monitor progress:

```bash
kubectl get applications -n argocd | grep <eksClusterName>
kubectl get cluster.eks.aws.upbound.io -n crossplane-system
kubectl get managed
```

See [eks-clusters-config/README.md](eks-clusters-config/README.md) for per-file details.

---

# Platform Applications

Managed by [eks-application-chart/](eks-application-chart/README.md):

| App | Management cluster | EKS workload cluster |
|-----|-------------------|----------------------|
| Crossplane + providers | Yes (`rancher-desktop`) | No |
| Argo CD bootstrap | Yes (`rancher-desktop`) | Optional |
| Metrics Server | No | Yes |
| Kyverno + policies | No | Yes |
| KEDA | No | Yes |
| Prometheus | No | Yes |
| Karpenter | No | Yes |
| AWS Load Balancer Controller | No (Pod Identity CRs on mgmt) | Yes |
| External DNS | No | Yes |
| Python sample app | No | Yes |

---

# Validation

Validate all charts:

```bash
helm lint .

helm lint eks-cluster-chart

helm lint eks-application-chart

helm lint helm-any-resource-chart
```

Render templates:

```bash
helm template bootstrap .

helm template eks-cluster-chart ./eks-cluster-chart

helm template eks-application-chart ./eks-application-chart

helm template helm-any-resource-chart ./helm-any-resource-chart
```

---

# Troubleshooting

Check ArgoCD:

```bash
kubectl get applications -n argocd
```

Check Crossplane:

```bash
kubectl get providers

kubectl get providerconfigs

kubectl get managed
```

Check events:

```bash
kubectl get events -A --sort-by=.lastTimestamp
```

Check pods:

```bash
kubectl get pods -A
```

### Application stuck in Deleting

After removing a cluster config file, Applications may remain in `Deleting` while finalizers wait for child resources to be pruned. Inspect:

```bash
kubectl get application -n argocd eks-cluster-app-<name> -o yaml
kubectl get application -n argocd eks-cluster-chart-<name> -o yaml
kubectl get managed
kubectl describe cluster.eks.aws.upbound.io <name> -n crossplane-system
```

Common causes: node groups still terminating, platform apps holding load balancers, or Crossplane provider errors. Resolve the underlying AWS/Crossplane issue; Argo CD will remove the Application once all managed resources are gone.

---

# Security

Example cluster configs and root `values.yaml` use redacted placeholders for AWS account IDs, VPC/subnet IDs, and `publicAccessCidr`. Replace them with your own values before deploying.

Never commit:

- AWS credentials
- GitHub tokens
- kubeconfig files
- generated secrets

Use Kubernetes secrets for credentials.

Prefer IRSA for EKS workloads.

Follow least privilege IAM principles.

---

# Future Improvements

- Move `eks-application-chart`, `eks-cluster-chart`, and `helm-any-resource-chart` into dedicated repositories.
- Add CI validation.
- Add kubeconform validation.
- Add Helm unit tests.
- Add environment examples.
- Add automated EKS registration.
- Add Crossplane compositions.

---

# Author

Sanjay Sahu

DevOps • SRE • Platform Engineering

AWS • Kubernetes • EKS • ArgoCD • Crossplane • Helm • GitOps