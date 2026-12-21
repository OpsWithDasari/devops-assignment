output "instance_ids_by_name" {
  description = "EC2 instance name => instance ID."
  value       = module.ec2_fleet.instance_ids_by_name
}

output "private_ips_by_name" {
  description = "EC2 instance name => private IP."
  value       = module.ec2_fleet.private_ips_by_name
}
