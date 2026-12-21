module "ec2_instances" {

  source = "./modules/ec2"

  ami_id            = var.ami_id
  subnet_id         = var.subnet_id
  security_group_ids = var.security_group_ids

  environment = var.environment
  owner       = var.owner

  instances = {

    app-server-01 = {
      instance_type = "t3.micro"
      volume_type   = "gp3"
      volume_size   = 20
      key_name      = "dev-key-01"
    }

    app-server-02 = {
      instance_type = "t3.small"
      volume_type   = "gp2"
      volume_size   = 30
      key_name      = "dev-key-02"
    }

    app-server-03 = {
      instance_type = "t3.medium"
      volume_type   = "io1"
      volume_size   = 50
      iops          = 3000
      key_name      = "dev-key-03"
    }

    app-server-04 = {
      instance_type = "t3.large"
      volume_type   = "gp3"
      volume_size   = 40
      key_name      = "dev-key-04"
    }

    app-server-05 = {
      instance_type   = "t3.xlarge"
      volume_type     = "io2"
      volume_size     = 100
      iops            = 3000
      key_name        = "dev-key-05"
      prevent_destroy = true
    }
  }
}
