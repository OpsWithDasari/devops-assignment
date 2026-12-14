
locals {
  all_instances = merge(
    aws_instance.regular,
    aws_instance.protected
  )
}

output "instance_ids" {
  description = "Map of instance names to EC2 IDs"

  value = {
    for name, instance in local.all_instances :
    name => instance.id
  }
}

output "private_ips" {
  description = "Map of instance names to private IPs"

  value = {
    for name, instance in local.all_instances :
    name => instance.private_ip
  }
}
