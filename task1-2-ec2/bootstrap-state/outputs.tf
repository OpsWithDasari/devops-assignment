output "state_bucket_name" {
  value       = aws_s3_bucket.terraform_state.id
  description = "Use this value in the workload backend configuration."
}

output "lock_table_name" {
  value       = aws_dynamodb_table.terraform_locks.name
  description = "Use this value as the backend dynamodb_table."
}
