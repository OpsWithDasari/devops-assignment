variable "aws_region" {
  type        = string
  description = "AWS region used by the provider clients."
  default     = "ap-south-1"
}

variable "account_a_profile" {
  type        = string
  description = "AWS CLI profile authenticated to Account A."
  default     = "account-a"
}

variable "account_b_profile" {
  type        = string
  description = "AWS CLI profile authenticated to Account B."
  default     = "account-b"
}

variable "account_a_id" {
  type        = string
  description = "12-digit AWS Account A ID."
  default     = "000000000000"
}

variable "account_b_id" {
  type        = string
  description = "12-digit AWS Account B ID."
  default     = "111111111111"
}

variable "target_bucket_name" {
  type        = string
  description = "The one S3 bucket roleC may fully administer."
}

variable "ecr_repository_name" {
  type        = string
  description = "ECR repository the CI user may push to."
}

variable "ecs_cluster_name" {
  type        = string
  description = "ECS cluster containing the target service."
}

variable "ecs_service_name" {
  type        = string
  description = "Only this ECS service may be updated by CI."
}

variable "ecs_task_execution_role_arn" {
  type        = string
  description = "Exact task execution role ARN referenced by the ECS task definition."
}

variable "ecs_task_role_arn" {
  type        = string
  description = "Exact application task role ARN referenced by the ECS task definition."
}

variable "console_user_passwords" {
  description = "Initial passwords for the two console users. Pass securely through TF_VAR or a secret injection mechanism; never commit real passwords."
  type        = map(string)
  sensitive   = true
  default     = {}
}
