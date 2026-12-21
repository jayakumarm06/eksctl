variable "project" {
  default = "roboshop"
}

variable "environment" {
  default = "dev"
}

# profile from your local ~/.aws/credentials whose keys are copied to the workstation
variable "aws_profile" {
  type    = string
  default = "default"
}

# ec2-user password of the joindevops AMI, used for SSH from terraform
variable "ssh_password" {
  type      = string
  default   = "DevOps321"
  sensitive = true

}


##############################################

variable "aws_region" {
  type        = string
  default     = "us-east-1"
  description = "AWS region for the workstation and EKS cluster."
}

variable "aws_profile" {
  type        = string
  default     = "default"
  description = "Local ~/.aws/credentials profile read by locals.tf."
}

variable "cluster_name" {
  type        = string
  default     = "roboshop-dev"
  description = "EKS cluster name passed to eksctl."
}

variable "instance_type" {
  type        = string
  default     = "t3.micro"
  description = "EC2 instance type for the workstation."
}



variable "ssh_cidr" {
  type        = string
  default     = null
  description = "Optional CIDR override for port 22 (e.g., 203.0.113.10/32). Uses checkip.amazonaws.com when null."
}

