# eks-platform-tf

VPC + EKS on AWS, built from two reusable Terraform modules and wired together by a `dev` environment. State in S3 with native locking; no long-lived AWS keys.

![EKS cluster ACTIVE in the AWS console](docs/img/eks_cluster_console.png)


## What this is

Two modules are built and verified — `network` and `eks` — wired together by a `dev` environment.

`network` builds a VPC with two public and two private subnets across two AZs, an internet gateway, a single NAT and the route tables that connect them. `eks` builds the control plane, a managed node group in the private subnets, and the OIDC provider. Nodes carry only the three EKS managed policies; there are no long-lived keys anywhere in the repo. 

State lives in S3 with native file locking. `iam` — IRSA roles for the AWS Load Balancer Controller — is next, followed by `prod` and the CI workflow.

**Verified:** `terraform apply` builds it from zero in ~14 min. `terraform destroy` removes all 23 resources with no billable leftovers (0 NAT gateways, 0 EIPs, 0 clusters). *(recorded Dec. 12, 2026)*

## Status

`network` and `eks` modules apply and destroy cleanly against `dev`. `iam`, `prod` and CI are in progress.

## Architecture 

| Component | What it does |
|---|---|
| `bootstrap/` | S3 state bucket + versioning + encryption + public access block. Applied once, local state |
| `modules/network` | VPC, 2 public + 2 private subnets across 2 AZs, IGW, single NAT, route tables |
| `modules/eks` | Control plane, managed node group, OIDC provider for IRSA |
| `envs/dev` | Calls both modules; S3 backend with `use_lockfile = true` |

## Run it yourself

Prerequisites: Terraform >= 1.10, AWS credentials with admin in a scratch account.

```bash
# 1. state bucket + lock (once)
cd bootstrap && terraform init && terraform apply

# 2. point dev at it 
cd ../env/dev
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
- **Single NAT.** Cheap and honest for a demo. In production: one per AZ.
- **No `aws_eks_addon` resources.** EKS installs `vpc-cni`, `coredns` and `kube-proxy` automatically; managing them requires an import first and adds failure modes for no gain.
- **Nodes in private subnets only.** Public subnets hold the NAT and nothing else.


## What I'd do differently at production scale
- One AWS account per environment via Organizations — blast radius, not tidiness.
- VPC endpoints for ECR, S3 and CloudWatch to kill NAT data cost.
- One NAT per AZ.
- A real access model: `access_config {authentication_mode = "API" }` with access entries in code, instead of the default `CONFIG_MAP`.
- Argo CD or Flux for workloads once there are more than one application.

## License 
MIT — see [LICENSE](LICENSE).
