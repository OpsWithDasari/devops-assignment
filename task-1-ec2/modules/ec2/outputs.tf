output "instance_ids" {

  description = "Instance name mapped to EC2 instance ID"

  value = merge(

    {
      for name, instance in aws_instance.standard :
      name => instance.id
    },

    {
      for name, instance in aws_instance.protected :
      name => instance.id
    }

  )
}


output "private_ips" {

  description = "Instance name mapped to private IP"

  value = merge(

    {
      for name, instance in aws_instance.standard :
      name => instance.private_ip
    },

    {
      for name, instance in aws_instance.protected :
      name => instance.private_ip
    }

  )
}
