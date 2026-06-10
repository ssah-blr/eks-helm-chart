# AGENTS.md

## Project Context

This repository provisions and bootstraps AWS EKS clusters from a Rancher Desktop Kubernetes cluster running locally on a MacBook Pro.

The Rancher Desktop cluster acts as the management cluster.

## Bootstrap Prerequisites

Before using this repository:

### 1. Rancher Desktop Cluster

A local Rancher Desktop Kubernetes cluster must already exist and be operational.

Verify:

```bash
kubectl get nodes
```

### 2. AWS Credentials

AWS CLI must already be configured:

```bash
aws configure
aws configure list
```

### 3. Install ArgoCD

Use the argo-helm chart (release name `argocd`, version matching
`argocdBootstrap.charttargetRevision`) so the GitOps-managed
`argocd-in-cluster` Application can adopt it later:

```bash
helm repo add argo https://argoproj.github.io/argo-helm

helm install argocd argo/argo-cd \
  --namespace argocd \
  --create-namespace \
  --version 7.8.5
```

### 4. Add Repository to ArgoCD

Connect to ArgoCD UI and register this GitHub repository using a GitHub Personal Access Token.

### 5. Create AWS Credential Secrets

For Crossplane:

```bash
kubectl create secret generic aws-secret \
  --namespace crossplane-system \
  --from-file=credentials=$HOME/.aws/credentials
```

For ArgoCD:

```bash
kubectl create secret generic aws-secret \
  -n argocd \
  --from-file=credentials=$HOME/.aws/credentials
```

## Main Objectives

1. Install Crossplane.
2. Install AWS Provider.
3. Provision EKS clusters defined in `eks-clusters-config/`.
4. Register EKS clusters with ArgoCD.
5. Install Kubernetes platform applications defined in `eks-application-chart/`.

## Repository Components

### Root Chart

Responsible for:

- Bootstrap Application
- ApplicationSet generation
- EKS application orchestration

### eks-cluster-chart

Responsible for:

- EKS clusters
- Node groups
- Access entries
- Security groups
- Addons

### eks-application-chart

Responsible for:

- Crossplane
- ArgoCD bootstrap
- Karpenter
- Metrics Server
- External DNS
- AWS Load Balancer Controller
- KEDA
- Prometheus
- Kyverno policies

### helm-any-resource-chart

Generic helper chart for arbitrary Kubernetes resources.

## AI Development Rules

- Do not hardcode AWS account IDs.
- Do not hardcode cluster names.
- Do not hardcode ARNs.
- Do not commit credentials, secrets, tokens, or kubeconfigs.
- Prefer reusable Helm templates.
- Prefer ApplicationSets over individual Applications where possible.
- Support multi-cluster deployments.
- Keep changes small and reviewable.
- Explain major architecture changes before implementation.

Always validate:

```bash
helm lint .
helm template .
```