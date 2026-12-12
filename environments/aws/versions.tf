terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  # Backend en el root efectivo. Bucket y region se entregan con
  # terraform init -backend-config (ver README). El state de U3 usa su propia clave.
  backend "s3" {
    key          = "u3/aws/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
