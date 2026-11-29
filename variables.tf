variable "aws_region" {
  description = "AWS region to deploy the capstone infrastructure"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used for naming AWS resources"
  type        = string
  default     = "aws-capstone"
}

variable "vpc_cidr" {
  description = "CIDR block for the custom VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type" {
  description = "EC2 instance type (t2.micro / t3.micro are Free Tier eligible)"
  type        = string
  default     = "t3.micro"
}

variable "github_repo_url" {
  description = "GitHub repository URL to clone onto EC2 instances"
  type        = string
  default     = "https://github.com/AyushmaanChauhan/aws-capstone-projec.git"
}

variable "allowed_ssh_cidr" {
  description = "Your public IP in CIDR notation for SSH access (e.g. 1.2.3.4/32). Leave empty to disable SSH."
  type        = string
  default     = ""
}
