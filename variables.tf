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

###############################################################

# leave null = auto-detect your current public IP. Set e.g. "1.2.3.4/32" to fix it.
variable "ssh_cidr" {
  type    = string
  default = null
}

# t3.micro (1 GB) is too small for docker + eksctl + cloud-init
variable "instance_type" {
  type    = string
  default = "t3.micro"
}


# "latest" or a pinned version without "v", e.g. "0.210.0" (run `eksctl version` on the workstation, then pin it)
variable "eksctl_version" {
  type    = string
  default = "latest"
}



