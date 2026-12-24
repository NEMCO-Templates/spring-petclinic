variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "ami_id" {
  description = "Amazon Machine Image ID"
  type        = string
  default     = "ami-0864a011ed449f3f0"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "security_group_name" {
  description = "Existing security group name"
  type        = string
  default     = "alltrafic"
}

variable "key_name" {
  description = "Existing AWS key pair name"
  type        = string
  default     = "mujahed"
}
