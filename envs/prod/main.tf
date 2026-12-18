terraform {
  required_version = ">1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" { region = "us-east-1" }

module "network" {
  source = "../../modules/network"

  name                      = "eks-platform-prod"
  vpc_cidr                  = "10.1.0.0/16"
  azs                       = ["us-east-1a", "us-east-1b"]
  public_subnet_cidrs       = ["10.1.0.0/24", "10.1.1.0/24"]
  private_subnet_cidrs      = ["10.1.10.0/24", "10.1.11.0/24"]
  tags = {
    Environment = "prod"
    Project     = "eks-platform"
  }
}


module "eks" {
  source = "../../modules/eks"

  cluster_name              = "eks-platform-prod"
  cluster_version           = "1.26"
  vpc_id                    = module.network.vpc_id
  subnet_ids                = module.network.private_subnet_ids
  node_instance_types       = ["t3.small"]
  tags = {
    Environment = "prod"
    Project     = "eks-platform"
  }
}

module "iam" {
  source = "../../modules/iam"

  cluster_name      = "eks-platform-prod"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer_url   = module.eks.oidc_issuer_url
  tags = {
    Environment = "prod"
    Project     = "eks-platform"
  }
}
