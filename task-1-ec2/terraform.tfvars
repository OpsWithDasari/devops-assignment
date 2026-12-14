
ami_id             = "ami-xxxxxxxxxxxxxxxxx"
subnet_id          = "subnet-xxxxxxxx"
security_group_ids = ["sg-xxxxxxxx"]

aws_region = "ap-south-1"

environment = "Dev"
owner       = "DevOps-Team"

protected_instance_name = "production-db"

instances = {

  web-server = {
    instance_type = "t3.micro"
    volume_type   = "gp3"
    volume_size   = 20
    key_name      = "web-key"
  }

  app-server = {
    instance_type = "t3.small"
    volume_type   = "gp3"
    volume_size   = 30
    key_name      = "app-key"
  }

  monitoring-server = {
    instance_type = "t3.medium"
    volume_type   = "gp2"
    volume_size   = 40
    key_name      = "monitor-key"
  }

  database-server = {
    instance_type = "m5.large"
    volume_type   = "io2"
    volume_size   = 100
    key_name      = "db-key"
    iops          = 5000
  }

  production-db = {
    instance_type = "r5.large"
    volume_type   = "gp3"
    volume_size   = 100
    key_name      = "production-key"
  }
}
