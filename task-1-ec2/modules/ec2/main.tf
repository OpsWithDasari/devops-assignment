# Normal EC2 instances

resource "aws_instance" "standard" {

  for_each = {
    for name, config in var.instances :
    name => config
    if !config.prevent_destroy
  }

  ami                    = var.ami_id
  instance_type          = each.value.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids
  key_name               = each.value.key_name

  root_block_device {

    volume_type = each.value.volume_type
    volume_size = each.value.volume_size
    iops        = each.value.iops

    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name        = each.key
    Environment = var.environment
    Owner       = var.owner
  }
}


# Protected EC2 instance

resource "aws_instance" "protected" {

  for_each = {
    for name, config in var.instances :
    name => config
    if config.prevent_destroy
  }

  ami                    = var.ami_id
  instance_type          = each.value.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids
  key_name               = each.value.key_name

  root_block_device {

    volume_type = each.value.volume_type
    volume_size = each.value.volume_size
    iops        = each.value.iops

    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name        = each.key
    Environment = var.environment
    Owner       = var.owner
  }

  lifecycle {
    prevent_destroy = true
  }
}
