locals {
  all_instance_ids = merge(
    { for name, instance in aws_instance.protected : name => instance.id },
    { for name, instance in aws_instance.standard  : name => instance.id }
  )

  all_private_ips = merge(
    { for name, instance in aws_instance.protected : name => instance.private_ip },
    { for name, instance in aws_instance.standard  : name => instance.private_ip }
  )
}

output "instance_ids_by_name" {
  description = "Map of EC2 logical name to instance ID."
  value       = local.all_instance_ids
}

output "private_ips_by_name" {
  description = "Map of EC2 logical name to private IP."
  value       = local.all_private_ips
}
