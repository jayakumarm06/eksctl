variable "project" {
  default = "roboshop"
}

variable "environment" {
  default = "dev"
}

# profile from your local ~/.aws/credentials whose keys are copied to the workstation
# variable "aws_profile" {
#   type    = string
#   default = "default"
# }

# ec2-user password of the joindevops AMI, used for SSH from terraform
variable "ssh_password" {
  type      = string
  default   = "DevOps321"
  sensitive = true

}



variable "instance_type" {
  type    = string
  default = "t3.micro"
}

# keep kubectl within one minor version of the cluster version in eks.yaml
variable "kubectl_version" {
  type    = string
  default = "1.31.0"
}

variable "eksctl_version" {
  type    = string
  default = "0.200.0"
}
