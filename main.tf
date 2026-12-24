provider "aws" {
  region = var.aws_region
}

resource "aws_instance" "tomcat_server" {
  ami           = var.ami_id
  instance_type = var.instance_type

  security_groups = [var.security_group_name]

  key_name = var.key_name

  tags = {
    Name = "tomcat-server"
  }
}
