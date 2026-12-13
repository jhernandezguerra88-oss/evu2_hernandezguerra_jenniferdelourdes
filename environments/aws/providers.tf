provider "aws" {
  region = var.aws_region

  # Etiquetas heredadas de U2; los recursos nuevos de U3 declaran fase = U3.
  default_tags {
    tags = local.tags_u2
  }
}
