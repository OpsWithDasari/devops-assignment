data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

module "ec2_fleet" {
  source = "./modules/ec2-fleet"

  instances          = var.instances
  ami_id             = data.aws_ssm_parameter.al2023_ami.value
  subnet_id          = var.subnet_id
  security_group_ids = var.security_group_ids
  common_tags        = var.common_tags
}
