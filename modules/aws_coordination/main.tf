# Bucket privado de coordinacion de ensayos (bloqueo, solicitudes de detencion,
# registros UTC y token del operador). Es independiente del backend de Terraform.
resource "aws_s3_bucket" "this" {
  #checkov:skip=CKV_AWS_18:Registros de acceso fuera de alcance; los eventos de ensayo se guardan en events/
  #checkov:skip=CKV_AWS_21:Versionado innecesario: objetos efimeros de un laboratorio con expiracion y destroy al cierre
  #checkov:skip=CKV_AWS_144:Replicacion entre regiones fuera de alcance (laboratorio de una sola region)
  #checkov:skip=CKV_AWS_145:SSE-S3 (AES256) por restriccion de Learner Lab: no se crean ni administran claves KMS
  #checkov:skip=CKV2_AWS_62:Notificaciones de eventos fuera de alcance; el Portal registra sus propios eventos
  bucket        = "${var.prefix}-ctrl"
  force_destroy = var.force_destroy
  tags          = merge(var.tags, { Name = "${var.prefix}-ctrl" })
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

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
    resources = [aws_s3_bucket.this.arn, "${aws_s3_bucket.this.arn}/*"]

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
  bucket     = aws_s3_bucket.this.id
  policy     = data.aws_iam_policy_document.solo_tls.json
  depends_on = [aws_s3_bucket_public_access_block.this]
}
