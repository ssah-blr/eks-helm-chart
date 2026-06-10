# IAM Permissions for EKS Platform Addons

This document describes AWS IAM requirements for platform components in this repository.

**Rules:**

- Never commit production credentials, access keys, or IAM role ARNs in Git.
- Default addon configuration lives in `eks-application-chart/files/*-values.yaml`.
- Pass role ARNs and other overrides via Helm values (ApplicationSet or cluster config) when an addon needs a pre-provisioned IAM role.
- Version pins live in `eks-application-chart/values/values.yaml`.

## Management cluster credentials

These run on the Rancher Desktop management cluster and are required before EKS clusters are provisioned.

### Crossplane AWS provider

| Item | Value |
|------|-------|
| Secret | `crossplane-system/aws-secret` (key: `credentials`) |
| ProviderConfig | `default` — see `eks-application-chart/files/crossplane-aws-provider-config-values.yaml` |
| Bootstrap | Create the secret manually (see `AGENTS.md`) |

The IAM principal in this secret must be able to provision EKS platform resources via Crossplane (EKS, EC2, IAM, and related APIs used by `eks-cluster-chart` and pod-identity templates). Scope permissions to what your environment allows; do not store the policy in this repo.

### Argo CD (EKS cluster registration)

| Item | Value |
|------|-------|
| Secret | `argocd/aws-secret` (key: `credentials`) |
| Config | `eks-application-chart/files/argocd-values.yaml` (`awsAuth` enabled by default) |

Used by `argocd-server` and the application controller to generate EKS tokens via `awsAuthConfig`. The principal needs `eks:DescribeCluster` and permission to obtain credentials for clusters registered in Argo CD (see EKS access entries below).

## EKS cluster access (Crossplane)

Default cluster admin access for the management principal is configured in `eks-application-chart/files/eks-cluster-chart-values.yaml`:

- **Access entry:** `argocd`
- **Principal:** built from `awsAccount` + `principalUser` (`admin` by default) in `eks-cluster-chart/templates/access-entries.yaml`
- **Policy:** `AmazonEKSClusterAdminPolicy` (cluster scope)

Ensure the IAM user or role in `argocd/aws-secret` matches the configured principal (or override `principalUser` / `principalArn` via Helm values).

## Workload cluster addons

### AWS Load Balancer Controller (default: EKS Pod Identity)

| Item | Value |
|------|-------|
| Namespace / SA | `kube-system/aws-load-balancer-controller` |
| Helm values file | `eks-application-chart/files/aws-load-balancer-controller-values.yaml` |
| IAM provisioning | `eks-application-chart/files/aws-lb-controller-pod-identity-values.yaml` |

**Default path (recommended):** When `apps.awsLoadBalancerController.enabled` is true, Crossplane on the management cluster provisions:

1. IAM policy (from `files/aws-lb-controller-iam-policy.json`)
2. IAM role trusted by `pods.eks.amazonaws.com`
3. `PodIdentityAssociation` for the controller service account

Requires the `eks-pod-identity-agent` EKS addon (enabled by default in `files/eks-cluster-chart-values.yaml`).

**Optional IRSA:** Set `awsLoadBalancerController.serviceAccount.roleArn` via Helm values to annotate the service account instead. Use this only if you are not using the default Pod Identity flow.

**Reference:** [AWS LB Controller IAM policy](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/deploy/installation/#iam-permission)

### External DNS

| Item | Value |
|------|-------|
| Namespace / SA | `external-dns/external-dns` |
| Helm values file | `eks-application-chart/files/external-dns-values.yaml` |
| Override | `externalDns.serviceAccount.roleArn` (Helm values) |

**Required when enabled:** Create an IAM role with Route53 permissions (list hosted zones, change record sets). Scope to specific hosted zone ARNs where possible. The chart adds the `eks.amazonaws.com/role-arn` annotation only when `roleArn` is set.

Optional overrides: `externalDns.domainFilters`, `externalDns.txtOwnerId`, `externalDns.policy` (default: `upsert-only`).

### Karpenter

| Item | Value |
|------|-------|
| Namespace / SA | `karpenter/karpenter` |
| Helm values file | `eks-application-chart/files/karpenter-values.yaml` |
| Override | `karpenter.serviceAccount.roleArn` (Helm values) |

**Required when enabled:** Create an IAM role with permissions for EC2 instance lifecycle, EKS node group / cluster describe, `iam:PassRole` for node instance roles, and optionally SQS for interruption handling. Set `karpenter.settings.clusterEndpoint` and `karpenter.settings.interruptionQueue` via Helm values when needed.

**Reference:** [Karpenter IAM permissions](https://karpenter.sh/docs/getting-started/getting-started-with-karpenter/)

## Example: override via cluster config

To pass a pre-provisioned IRSA role for External DNS in `eks-clusters-config/<cluster>.yaml`, extend the ApplicationSet inline values (or add fields to the cluster config generator) — for example:

```yaml
externalDns:
  serviceAccount:
    roleArn: arn:aws:iam::<account-id>:role/<role-name>
  domainFilters:
    - example.com
  txtOwnerId: <cluster-name>
```

Same pattern applies to `karpenter.serviceAccount.roleArn` and optional `awsLoadBalancerController.serviceAccount.roleArn`.
