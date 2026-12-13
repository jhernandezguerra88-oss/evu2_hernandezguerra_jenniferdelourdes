output "bucket_id" {
  value = terraform_data.bucket.output.bucket
}

output "bucket_arn" {
  value = "arn:aws:s3:::${terraform_data.bucket.output.bucket}"
}
