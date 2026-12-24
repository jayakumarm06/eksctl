locals {
  ami_id   = data.aws_ami.main.id
  my_ip    = "${chomp(data.http.my_ipv4.response_body)}/32"
  eks_yaml = "/home/ec2-user/eks.yaml"


  # Reads `metadata.name` from eks.yaml if it is standard YAML/JSON.
  # If eks.yaml uses a different structure or template syntax, replace this
  # with a hardcoded string matching `metadata.name` inside eks.yaml.
  # eks_config   = yamldecode(file("${path.module}/eks.yaml"))
  # cluster_name = try(local.eks_config.metadata.name, "roboshop-dev")

  eks = yamldecode(file("${path.module}/eks.yaml"))

  # read keys of var.aws_profile from your local ~/.aws/credentials (what "aws configure" wrote)
  aws_profile_block = regex("(?s)\\[${var.aws_profile}\\]([^\\[]*)", file(pathexpand("~/.aws/credentials")))[0]
  aws_access_key    = sensitive(regex("aws_access_key_id\\s*=\\s*(\\S+)", local.aws_profile_block)[0])
  aws_secret_key    = sensitive(regex("aws_secret_access_key\\s*=\\s*(\\S+)", local.aws_profile_block)[0])


  common_tags = {
    Project     = var.project
    Environment = var.environment
    Terraform   = "true"
    Name        = "${var.project}-${var.environment}-eksctl-workstation"
  }
}


