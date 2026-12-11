terraform {
  backend "s3" {
    key          = "dev/terraform.tfstate"
    region       = "us-east-1"
    encryption   = true
    use_lockfile = true
  }
}
