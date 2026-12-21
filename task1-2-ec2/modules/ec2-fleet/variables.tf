variable "instances" {
  description = "All EC2 instances. The map key is the stable logical instance name."
  type = map(object({
    instance_type      = string
    root_volume_type   = string
    root_volume_size   = number
    root_volume_iops   = optional(number)
    key_name           = string
    public_key_openssh = string
    environment        = string
    owner              = string
    protect_from_destroy = optional(bool, false)
  }))

  validation {
    condition     = length(var.instances) == 5
    error_message = "This assignment expects exactly five EC2 instances."
  }

  validation {
    condition = alltrue([
      for name, instance in var.instances :
      contains(["gp2", "gp3", "io1", "io2", "st1", "sc1", "standard"], instance.root_volume_type)
    ])
    error_message = "Each root_volume_type must be a supported EBS volume type."
  }

  validation {
    condition = alltrue([
      for name, instance in var.instances :
      contains(["io1", "io2"], instance.root_volume_type)
      ? try(instance.root_volume_iops, 0) > 0
      : true
    ])
    error_message = "io1/io2 volumes must specify root_volume_iops greater than zero."
  }
}

variable "ami_id" {
  description = "AMI ID used for all five instances. Defaults to the latest Amazon Linux 2023 SSM parameter in the root module."
  type        = string
}

variable "subnet_id" {
  description = "Subnet in which to launch the instances."
  type        = string
}

variable "security_group_ids" {
  description = "Security groups attached to each instance."
  type        = list(string)
}

variable "common_tags" {
  description = "Additional tags applied to every EC2 instance and key pair."
  type        = map(string)
  default     = {}
}
