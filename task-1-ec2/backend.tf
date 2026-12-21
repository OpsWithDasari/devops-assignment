terraform {
  backend "s3" {
    bucket = "devops-assignment-bucket"
    key = "ec2-multi-instance/dev/terraform.tfstate"
    region = "ap-south-1"
    encrypt = true
    dynamodb_table = "terraform-state-lock"
  }
}
