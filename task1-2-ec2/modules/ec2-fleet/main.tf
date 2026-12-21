# Create one EC2 key pair per map entry. The public key is supplied as input;
# the private key must remain with the operator/CI secret store and is not managed here.
resource "aws_key_pair" "this" {
  for_each   = var.instances
  key_name   = each.value.key_name
  public_key = each.value.public_key_openssh

  tags = merge(var.common_tags, {
    Name        = each.value.key_name
    Environment = each.value.environment
    Owner       = each.value.owner
  })
}

locals {
  protected_instances = {
    for name, instance in var.instances : name => instance
    if instance.protect_from_destroy
  }

  standard_instances = {
    for name, instance in var.instances : name => instance
    if !instance.protect_from_destroy
  }
}

# Protected fleet subset. Lifecycle meta-arguments are static in Terraform,
# so the protected subset has its own resource block.
resource "aws_instance" "protected" {
  for_each = local.protected_instances

  ami                    = var.ami_id
  instance_type          = each.value.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids
  key_name               = aws_key_pair.this[each.key].key_name

  root_block_device {
    volume_type = each.value.root_volume_type
    volume_size = each.value.root_volume_size
    iops        = contains(["io1", "io2"], each.value.root_volume_type) ? each.value.root_volume_iops : null
    encrypted   = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  monitoring = true

  tags = merge(var.common_tags, {
    Name        = each.key
    Environment = each.value.environment
    Owner       = each.value.owner
  })

  lifecycle {
    prevent_destroy = true
  }
}

# Standard fleet subset. It is also driven by the same single input map.
resource "aws_instance" "standard" {
  for_each = local.standard_instances

  ami                    = var.ami_id
  instance_type          = each.value.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids
  key_name               = aws_key_pair.this[each.key].key_name

  root_block_device {
    volume_type = each.value.root_volume_type
    volume_size = each.value.root_volume_size
    iops        = contains(["io1", "io2"], each.value.root_volume_type) ? each.value.root_volume_iops : null
    encrypted   = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  monitoring = true

  tags = merge(var.common_tags, {
    Name        = each.key
    Environment = each.value.environment
    Owner       = each.value.owner
  })
}
