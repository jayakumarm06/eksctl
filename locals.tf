# locals {
#   ami_id   = data.aws_ami.main.id
#   my_ip    = "${chomp(data.http.my_ipv4.response_body)}/32"
#   eks_yaml = "/home/ec2-user/eks.yaml"

#   # read keys of var.aws_profile from your local ~/.aws/credentials (what "aws configure" wrote)
#   aws_profile_block = regex("(?s)\\[${var.aws_profile}\\]([^\\[]*)", file(pathexpand("~/.aws/credentials")))[0]
#   aws_access_key    = sensitive(regex("aws_access_key_id\\s*=\\s*(\\S+)", local.aws_profile_block)[0])
#   aws_secret_key    = sensitive(regex("aws_secret_access_key\\s*=\\s*(\\S+)", local.aws_profile_block)[0])


#   common_tags = {
#     Project     = var.project
#     Environment = var.environment
#     Terraform   = "true"
#     Name        = "${var.project}-${var.environment}-eksctl-workstation"
#   }
# }


##################################################################################################################################

locals {
  ami_id   = data.aws_ami.main.id
  ssh_user = "ec2-user"
  eks_yaml = "/home/ec2-user/eks.yaml"

  # your current public IP (or var.ssh_cidr if you set it)
  my_ip = var.ssh_cidr != null ? var.ssh_cidr : "${chomp(data.http.my_ipv4.response_body)}/32"

  # cluster name / region / version come from eks.yaml, so create, delete and
  # "aws configure" can never disagree
  eks_cfg        = yamldecode(file("${path.module}/eks.yaml"))
  cluster_name   = local.eks_cfg.metadata.name
  cluster_region = try(local.eks_cfg.metadata.region, "us-east-1")
  k8s_version    = try(tostring(local.eks_cfg.metadata.version), "") # keep it quoted in eks.yaml: "1.34"

  # read keys of var.aws_profile from your local ~/.aws/credentials (what "aws configure" wrote)
  aws_profile_block = regex("(?s)\\[${var.aws_profile}\\]([^\\[]*)", file(pathexpand("~/.aws/credentials")))[0]
  aws_access_key    = sensitive(regex("aws_access_key_id\\s*=\\s*(\\S+)", local.aws_profile_block)[0])
  aws_secret_key    = sensitive(regex("aws_secret_access_key\\s*=\\s*(\\S+)", local.aws_profile_block)[0])
  # temporary credentials (SSO / assume-role) also have a session token
  aws_session_token = try(sensitive(regex("aws_session_token\\s*=\\s*(\\S+)", local.aws_profile_block)[0]), null)

  common_tags = {
    Project     = var.project
    Environment = var.environment
    Terraform   = "true"
    Name        = "${var.project}-${var.environment}-eksctl-workstation"
  }
}

