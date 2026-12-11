locals {
  ami_id   = data.aws_ami.main.id
  my_ip    = "${chomp(data.http.my_ipv4.response_body)}/32"
  eks_yaml = "/home/ec2-user/eks.yaml"

  # read keys of var.aws_profile from your local ~/.aws/credentials (what "aws configure" wrote)
  # aws_profile_block = regex("(?s)\\[${var.aws_profile}\\]([^\\[]*)", file(pathexpand("~/.aws/credentials")))[0]
  # aws_access_key    = sensitive(regex("aws_access_key_id\\s*=\\s*(\\S+)", local.aws_profile_block)[0])
  # aws_secret_key    = sensitive(regex("aws_secret_access_key\\s*=\\s*(\\S+)", local.aws_profile_block)[0])
  credentials_path = pathexpand("~/.aws/credentials")
  credentials_raw  = fileexists(local.credentials_path) ? file(local.credentials_path) : ""

  # Matches lines after [profile] until a line starting with '[' or end of file
  profile_matches = regexall(
    "(?m)^\\[${var.aws_profile}\\][ \\t]*\\r?\\n((?:[ \\t]*[^\\[\\r\\n].*\\r?\\n|[ \\t]*\\r?\\n)*)",
    local.credentials_raw
  )

  aws_profile_block = length(local.profile_matches) > 0 ? local.profile_matches[0][0] : ""

  access_key_matches = local.aws_profile_block != "" ? regexall("(?m)^[ \\t]*aws_access_key_id[ \\t]*=[ \\t]*(\\S+)", local.aws_profile_block) : []
  secret_key_matches = local.aws_profile_block != "" ? regexall("(?m)^[ \\t]*aws_secret_access_key[ \\t]*=[ \\t]*(\\S+)", local.aws_profile_block) : []

  aws_access_key = sensitive(length(local.access_key_matches) > 0 ? local.access_key_matches[0][0] : null)
  aws_secret_key = sensitive(length(local.secret_key_matches) > 0 ? local.secret_key_matches[0][0] : null)

  common_tags = {
    Project     = var.project
    Environment = var.environment
    Terraform   = "true"
    Name        = "${var.project}-${var.environment}-eksctl-workstation"
  }
}
