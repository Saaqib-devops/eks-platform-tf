# eks-platform-tf

VPC + EKS on AWS, built from three reusable Terraform modules and wired together by `dev` and `prod` environments. State in S3 with native locking; CI deploys over OIDC, so there are no long-lived AWS keys.

![EKS cluster ACTIVE in the AWS console](docs/img/eks_cluster_console.png)

## What this is

`network` builds a VPC with two public and two private subnets across two AZs, an internet gateway, a single NAT and the route tables that connect them. `eks` builds the control plane, a managed node group in the private subnets, and the OIDC provider used for IRSA. `iam` builds the IRSA role the AWS Load Balancer Controller assumes, with the trust policy pinned to that service account.

`dev` and `prod` both call the same three modules; they differ only in CIDR ranges, cluster name and state key.

State lives in S3 with native file locking. Pull requests run `fmt`, `tflint`, `validate` and `plan`, and the plan is posted as a PR comment. Merges to `main` that touch `envs/dev/**` apply `dev`. `prod` is applied manually via `workflow_dispatch` behind a `production` environment with required reviewers.

**Verified:**
- `dev`: `terraform apply` from zero in ~13 min through GitHub Actions; `terraform destroy` removed all 26 managed resources (0 NAT gateways, 0 EIPs, 0 clusters). *(Dec. 16, 2026)*
- `prod`: `terraform apply` of 26 managed resources through `apply-prod`; an nginx workload ran on the nodes; `terraform destroy` removed all 26 with no EKS, EC2, NAT or EIP resources remaining. *(Dec. 19–20, 2026)*

## Architecture

| Component | What it does |
|---|---|
| `bootstrap/` | S3 state bucket + versioning + encryption + public access block. Applied once, local state |
| `modules/network` | VPC, 2 public + 2 private subnets across 2 AZs, IGW, single NAT, route tables |
| `modules/eks` | Control plane, managed node group, OIDC provider for IRSA |
| `modules/iam` | IRSA role for the AWS Load Balancer Controller |
| `envs/dev` | Calls all three modules; state key `dev/terraform.tfstate` |
| `envs/prod` | Calls all three modules; `10.1.0.0/16`, state key `prod/terraform.tfstate` |
| `k8s/` | Sample workload manifests: nginx deployment + ClusterIP service |
| `.github/workflows/` | `lint.yml` (fmt + tflint), `deploy.yml` (PR plan + dev apply), `apply-prod.yml` (manual, gated) |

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

## Sample Workload
```bash
kubectl apply -f k8s/
kubectl rollout status deployment/web
kubectl get pods -o wide
kubectl get svc web
```

![Prod Nodes ready](docs/img/prod-kubectl-nodes.png)

![Prod workload running](docs/img/prod-kubectl-pods.png)


## Cluster Access
The cluster uses `authentication_mode = "API_AND_CONFIG_MAP"` with `bootstrap_cluster_creator_admin_permissions = true`. On creation EKS creates access entries for the creating IAM principal and the node role, so CI and the nodes have access without an aws-auth ConfigMap.

A human operator's IAM role is not in the repository. It is granted after apply, at runtime:
```bash
ROLE_NAME=$(aws sts get-caller-identity --query Arn --output text | awk -F/ '{print $2}')
PRINCIPAL=$(aws iam get-role --role-name "$ROLE_NAME" --query Role.Arn --output text)

aws eks create-access-entry --cluster-name eks-platform-prod --principal-arn "$PRINCIPAL"
aws eks associate-access-policy --cluster-name eks-platform-prod --principal-arn "$PRINCIPAL" \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster
```
![EKS access entries](docs/img/eks-access.png)

The role ARN contains the account ID and an IAM Identity Center role name, so it stays out of a public repo. Resolve it with iam get-role — the assumed-role ARN from `sts get-caller-identity` is a session ARN, not a principal ARN, and EKS rejects it.


**Cost while running**: roughly $0.25/h — EKS control plane $0.10/h, 2x t3.small, NAT gateway $0.045/h plus data transfer. NAT data transfer is the hidden cost. An AWS Budget alarm at $10 is in place.


## Decisions, and why
- **Modules, not one flat root.** `dev` and `prod` consume the same modules. Copy-pasted resources drift; modules don't.
- **S3 + DynamoDB replaced by native S3 locking.** `use_lockfile` uses conditional writes on a lock file next to the state (Terraform >= 1.10). It removes a whole DynamoDB table and its permissions. DynamoDB locking is deprecated.
- **Partial backend config.** `backend.hcl` is gitignored, so the state bucket name — and the account ID inside it — never enters the repository.
- **CI deploy over OIDC, not keys.** The workflow assumes a role through GitHub's OIDC provider, with the trust policy `sub` limited to this repository's `pull_request`, `ref:refs/heads/main`, and `environment:production` subjects. One role does both plan and apply; Splitting it into a read-only plan role and a scoped apply role is the next step.
- **Prod apply is manual and gated**. `apply-prod.yml` runs on `workflow_dispatch` and uses the `production` GitHub environment with required reviewers, so no merge can create a prod cluster without a human approving it.
`API_AND_CONFIG_MAP`, not `API`. AWS only allows `CONFIG_MAP -> API_AND_CONFIG_MAP -> API`. Switching straight to `API` fails with `Unsupported authentication mode update`.
**No AWS credentials or ARNs in code**. Account-specific access is granted at runtime; see Cluster access.
- **Single NAT.** Cheap and honest for a demo. In production: one per AZ.
- **No `aws_eks_addon` resources.** EKS installs `vpc-cni`, `coredns` and `kube-proxy` automatically; managing them requires an import first and adds failure modes for no gain.
- **Nodes in private subnets only.** Public subnets hold the NAT and nothing else.


## What I'd do differently at production scale
- One AWS account per environment via Organizations — blast radius, not tidiness.
- VPC endpoints for ECR, S3 and CloudWatch to kill NAT data cost.
- One NAT per AZ.
- Move from `API_AND_CONFIG_MAP` to `API` once nothing depends on `aws-auth`, and manage access entries in code (or via Identity Center permission sets) instead of at runtime.
- Argo CD or Flux for workloads once there are more than one application.
- Split CI into a read-only plan role for PRs and an apply role scoped to `main` — currently one role does both.
- Run `tflint` with all warnings enabled; the current gate fails on errors only.


## License 
MIT — see [LICENSE](LICENSE).
