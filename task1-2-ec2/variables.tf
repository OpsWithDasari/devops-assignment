variable "aws_region" {
  description = "AWS region for the EC2 fleet."
  type        = string
  default     = "ap-south-1"
}

variable "subnet_id" {
  description = "Existing subnet ID. Use a private subnet for production workloads where appropriate."
  type        = string
}

variable "security_group_ids" {
  description = "Existing security group IDs. Do not expose SSH/RDP to the internet."
  type        = list(string)
}

variable "common_tags" {
  description = "Tags common to the fleet."
  type        = map(string)
  default     = {}
}

variable "instances" {
  description = "Single map input driving all five EC2 instances."
  type = map(object({
    instance_type        = string
    root_volume_type     = string
    root_volume_size     = number
    root_volume_iops     = optional(number)
    key_name             = string
    public_key_openssh   = string
    environment          = string
    owner                = string
    protect_from_destroy = optional(bool, false)
  }))
}
