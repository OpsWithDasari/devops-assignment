variable "ami_id" {
  description = "AMI ID for EC2 instances"
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID"
  type        = string
}

variable "security_group_ids" {
  description = "Security group IDs"
  type        = list(string)
}

variable "environment" {
  description = "Environment tag"
  type        = string
}

variable "owner" {
  description = "Owner tag"
  type        = string
}

variable "instances" {

  description = "Configuration for all EC2 instances"

  type = map(object({

    instance_type   = string
    volume_type     = string
    volume_size     = number
    key_name        = string
    iops            = optional(number)
    prevent_destroy = optional(bool, false)

  }))

  validation {
    condition = alltrue([
      for instance in values(var.instances) :
      contains(["gp2", "gp3", "io1", "io2"], instance.volume_type)
    ])

    error_message = "Volume type must be gp2, gp3, io1, or io2."
  }

  validation {
    condition = alltrue([
      for instance in values(var.instances) :
      contains(["io1", "io2"], instance.volume_type) == (instance.iops != null)
    ])

    error_message = "io1 and io2 volumes require IOPS. Other supported volume types must not specify IOPS."
  }
}
