terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" { region = "us-east-1" }

module "network" {
  source = "../../modules/network"

  name                 = "eks-platform-dev"
  vpc_cidr             = "10.0.0.0/16"
  azs                  = ["us-east-1a", "us-east-1b"]
  public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24"]
  private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
  tags = {
    Environment = "dev"
    Project     = "eks-platform"
  }
}


output "vpc_id" { value = module.network.vpc_id }
output "public_subnet_ids" { value = module.network.public_subnet_ids }
output "private_subnet_ids" { value = module.network.private_subnet_ids }
output "nat_public_ip" { value = module.network.nat_public_ip }



module "eks" {
  source = "../../modules/eks"

  cluster_name    = "eks-platform-dev"
  cluster_version = "1.36"
  vpc_id          = module.network.vpc_id
  subnet_ids      = module.network.private_subnet_ids

  node_instance_types = ["t3.small"]
  node_desired_size   = 2
  node_min_size       = 1
  node_max_size       = 3

  tags = {
    Environment = "dev"
    Project     = "eks-platform"
  }
}

output "cluster_endpoint" { value = module.eks.cluster_endpoint }
output "cluster_id" { value = module.eks.cluster_id }
output "oidc_provider_arn" { value = module.eks.oidc_provider_arn }


module "iam" {
  source            = "../../modules/iam"
  cluster_name      = "eks-platform-dev"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer_url   = module.eks.oidc_issuer_url
  tags = {
    Environment = "dev"
    Project     = "eks-platform"
  }
}


output "irsa_role_arn" { value = module.iam.role_arn }
