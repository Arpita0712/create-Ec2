provider "aws" {
  region = var.aws_region
}

terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}
