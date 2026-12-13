# Bucket privado de coordinacion de ensayos (bloqueo, solicitudes de detencion,
# registros UTC y token del operador). Es independiente del backend de Terraform.
#
# Restriccion de Learner Lab: la politica de organizacion (SCP) niega
# s3:GetBucketObjectLockConfiguration y el recurso aws_s3_bucket del proveedor
# AWS la ejecuta siempre al leer el bucket, por lo que el apply falla con
# AccessDenied. El bucket se crea entonces con AWS CLI desde Terraform
# (terraform_data) y toda su configuracion de seguridad sigue declarada como
# recursos de Terraform (bloqueo de acceso publico, SSE, ciclo de vida y TLS).
data "aws_region" "current" {}

locals {
  bucket_name = "${var.prefix}-ctrl"
  tag_set = jsonencode({
    TagSet = [for k, v in merge(var.tags, { Name = "${var.prefix}-ctrl" }) : { Key = k, Value = v }]
  })
}

resource "terraform_data" "bucket" {
  input = {
    bucket = local.bucket_name
    region = data.aws_region.current.name
    force  = var.force_destroy
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" 2>/dev/null \
        || aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"
      aws s3api put-bucket-tagging --bucket "$BUCKET" --region "$REGION" --tagging "$TAGS"
    EOT

    environment = {
      BUCKET = local.bucket_name
      REGION = data.aws_region.current.name
      TAGS   = local.tag_set
    }
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" 2>/dev/null || exit 0
      if [ "$FORCE" = "true" ]; then
        aws s3 rb "s3://$BUCKET" --force --region "$REGION"
      else
        aws s3api delete-bucket --bucket "$BUCKET" --region "$REGION"
      fi
    EOT

    environment = {
      BUCKET = self.input.bucket
      REGION = self.input.region
      FORCE  = self.input.force
    }
  }
}

# El bucket creado antes con aws_s3_bucket queda fuera del estado sin destruirlo;
# ahora lo administra terraform_data.bucket (mismo nombre).
removed {
  from = aws_s3_bucket.this

  lifecycle {
    destroy = false
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = terraform_data.bucket.output.bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = terraform_data.bucket.output.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = terraform_data.bucket.output.bucket

  rule {
    id     = "expirar-registros-de-ensayo"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }

    expiration {
      days = 30
    }
  }
}

data "aws_iam_policy_document" "solo_tls" {
  statement {
    sid       = "SoloTransporteCifrado"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::${terraform_data.bucket.output.bucket}", "arn:aws:s3:::${terraform_data.bucket.output.bucket}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "this" {
  bucket     = terraform_data.bucket.output.bucket
  policy     = data.aws_iam_policy_document.solo_tls.json
  depends_on = [aws_s3_bucket_public_access_block.this]
}
