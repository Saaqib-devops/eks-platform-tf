variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version supported by EKS in the region"
  type        = string
}

variable "vpc_id" {
  description = "VPC the cluster and node group run in"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnet IDs for the control plane ENIs and nodes"
  type        = list(string)
}

variable "node_instance_types" {
  description = "Instance type for the managed nodes"
  type        = list(string)
  default     = ["t3.small"]
}


variable "node_desired_size" {
  description = "Desired node count"
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum node count"
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum node count"
  type        = number
  default     = 3
}

variable "tags" {
  description = "Tags applied to every resource"
  type        = map(string)
  default     = {}
}


