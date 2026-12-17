# eks-platform-tf

VPC + EKS on AWS, built from three reusable Terraform modules and wired together by a `dev` environment. State in S3 with native locking; CI deploys over OIDC, so there are no long-lived AWS keys.

![EKS cluster ACTIVE in the AWS console](docs/img/eks_cluster_console.png)


## What this is

`network` builds a VPC with two public and two private subnets across two AZs, an internet gateway, a single NAT and the route tables that connect them. `eks` builds the control plane, a managed node group in the private subnets, and the OIDC provider used for IRSA. `iam` builds the IRSA role the AWS Load Balancer Controller assumes, with the trust policy pinned to that service account.

State lives in S3 with native file locking. Pull requests run `fmt`, `validate` and `plan`; merges to `main` run `apply`.

**Verified:** `terraform apply` builds it from zero in ~13 min, triggered by a merge to `main` in GitHub Actions. `terraform destroy` removes all 26 resources with no billable leftovers (0 NAT gateways, 0 EIPs, 0 clusters). *(recorded Dec. 16, 2026)*

## Status

`network`, `eks` and `iam` modules apply and destroy cleanly against `dev` through CI. `prod` environment is next.

## Architecture 

| Component | What it does |
|---|---|
| `bootstrap/` | S3 state bucket + versioning + encryption + public access block. Applied once, local state |
| `modules/network` | VPC, 2 public + 2 private subnets across 2 AZs, IGW, single NAT, route tables |
| `modules/eks` | Control plane, managed node group, OIDC provider for IRSA |
| `modules/iam` | IRSA role for the AWS Load Balancer Controller |
| `envs/dev` | Calls all three modules; S3 backend with `use_lockfile = true` |

## Run it yourself

Prerequisites: Terraform >= 1.10, AWS credentials with admin in a scratch account.

```bash
# 1. state bucket + lock (once)
cd bootstrap && terraform init && terraform apply

# 2. point dev at it 
cd ../envs/dev
cp backend.hcl.example backend.hcl      # fill in the bucket name
terraform init -backend-config=backend.hcl

# 3. build
terraform plan -out=tfplan
terraform apply tfplan

# 4. get cluster resource
aws eks update-kubeconfig --name eks-platform-dev
kubectl get nodes

# 5. tear it down the same day
terraform destroy

```

**Cost while running**: roughly $0.25/h — EKS control plane $0.10/h, 2x t3.small, NAT gateway plus data transfer, NAT data transfer is the hidden cost. 


## Decisions, and why
- **Modules, not one flat root.** `dev` consumes the same module `prod` will. Copy-pasted resources drift; modules don't.
- **S3 + DynamoDB replaced by native S3 locking.** `use_lockfile` uses conditional writes on a lock file next to the state (Terraform >= 1.10). It removes a whole DynamoDB table and its permissions. DynamoDB locking is deprecated.
- **Partial backend config.** `backend.hcl` is gitignored, so the state bucket name — and the account ID inside it — never enters the repository.
- **CII deploy over OIDC, not keys.** The workflow assumes a role through GitHub's OIDC provider, with the trust policy `sub` limited to this repository's PRs and `main`. One role does both plan and apply; Splitting it into a read-only plan role and a scoped apply role is the next step. 
- **Single NAT.** Cheap and honest for a demo. In production: one per AZ.
- **No `aws_eks_addon` resources.** EKS installs `vpc-cni`, `coredns` and `kube-proxy` automatically; managing them requires an import first and adds failure modes for no gain.
- **Nodes in private subnets only.** Public subnets hold the NAT and nothing else.


## What I'd do differently at production scale
- One AWS account per environment via Organizations — blast radius, not tidiness.
- VPC endpoints for ECR, S3 and CloudWatch to kill NAT data cost.
- One NAT per AZ.
- A real access model: `access_config {authentication_mode = "API" }` with access entries in code, instead of the default `CONFIG_MAP`.
- Argo CD or Flux for workloads once there are more than one application.
- Split CI into a read-only plan role for PRs and an apply role scoped to `main` — currently one role does both.

## License 
MIT — see [LICENSE](LICENSE).
