variable "project" { default = "eks-platform" }
variable "region" { default = "us-east-1" }

variable "environment" {
  description = "Environment associated with the Terraform state bucket"
  type        = string
  default     = "shared"
}
