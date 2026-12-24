# resource "aws_security_group" "workstation" {
#   name        = local.common_tags.Name
#   description = "eksctl workstation"

#   ingress {
#     description = "SSH from my IP"
#     from_port   = 22
#     to_port     = 22
#     protocol    = "tcp"
#     cidr_blocks = [local.my_ip]
#   }

#   egress {
#     from_port   = 0
#     to_port     = 0
#     protocol    = "-1"
#     cidr_blocks = ["0.0.0.0/0"]
#   }

#   tags = local.common_tags
# }

# resource "aws_instance" "workstation" {
#   ami                    = local.ami_id
#   instance_type          = "t3.micro"
#   vpc_security_group_ids = [aws_security_group.workstation.id]

#   # installs aws cli, kubectl, eksctl
#   user_data                   = file("${path.module}/workstation.sh")
#   user_data_replace_on_change = true

#   root_block_device {
#     volume_type = "gp3"
#     volume_size = 50
#     tags        = local.common_tags
#   }

#   tags = local.common_tags
# }

# # Deletes the EKS cluster BEFORE the workstation is terminated.
# # It depends on the instance, so on "terraform destroy" this is destroyed first,
# # while the workstation (with eksctl + credentials) still exists.
# # Kept separate from cluster_create so it still runs even if creation failed.
# resource "terraform_data" "cluster_delete" {
#   input = {
#     host     = aws_instance.workstation.public_ip
#     password = var.ssh_password
#     eks_yaml = local.eks_yaml
#   }

#   provisioner "remote-exec" {
#     when = destroy
#     inline = [
#       # same file used for create; if this fails, destroy stops and the workstation is kept
#       "eksctl delete cluster -f ${self.input.eks_yaml} --disable-nodegroup-eviction --wait",
#     ]

#     connection {
#       type     = "ssh"
#       user     = "ec2-user"
#       password = self.input.password
#       host     = self.input.host
#     }
#   }
# }

# # Configures AWS credentials and creates the EKS cluster from eks.yaml
# resource "terraform_data" "cluster_create" {
#   depends_on = [terraform_data.cluster_delete]

#   # re-run when eks.yaml changes or the workstation is replaced
#   triggers_replace = [
#     aws_instance.workstation.id,
#     filemd5("${path.module}/eks.yaml"),
#   ]

#   connection {
#     type     = "ssh"
#     user     = "ec2-user"
#     password = var.ssh_password
#     host     = aws_instance.workstation.public_ip
#     timeout  = "5m"
#   }

#   provisioner "file" {
#     source      = "${path.module}/eks.yaml"
#     destination = local.eks_yaml
#   }

#   provisioner "remote-exec" {
#     inline = [
#       "set -e",
#       "echo 'waiting for user_data (tool installation) to finish...'",
#       "sudo cloud-init status --wait > /dev/null",
#       "aws configure set aws_access_key_id ${local.aws_access_key}",
#       "aws configure set aws_secret_access_key ${local.aws_secret_key}",
#       "aws configure set region us-east-1",
#       "aws sts get-caller-identity",
#       "eksctl version && kubectl version --client",
#       "eksctl create cluster -f ${local.eks_yaml}",
#       "kubectl get nodes",
#     ]
#   }
# }

##########################################################
resource "aws_security_group" "workstation" {
  name        = local.common_tags.Name
  description = "eksctl workstation"

  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.my_ip] # Must be CIDR, e.g. "x.x.x.x/32"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = local.common_tags
}

resource "aws_instance" "workstation" {
  ami                    = local.ami_id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.workstation.id]

  # Optional but recommended instead of static AWS keys in Terraform:
  # iam_instance_profile = aws_iam_instance_profile.workstation.name

  user_data                   = file("${path.module}/workstation.sh")
  user_data_replace_on_change = true

  root_block_device {
    volume_type = "gp3"
    volume_size = 50
    tags        = local.common_tags
  }

  tags = local.common_tags
}

# Deletes the EKS cluster BEFORE the workstation is terminated.
resource "terraform_data" "cluster_delete" {
  input = {
    host         = aws_instance.workstation.public_ip
    password     = var.ssh_password
    eks_yaml     = "/home/ec2-user/eks.yaml"
    cluster_name = local.cluster_name
    region       = "us-east-1"
  }

  provisioner "remote-exec" {
    when       = destroy
    on_failure = continue

    inline = [
      "set -u",
      "export PATH=$PATH:/usr/local/bin:/usr/bin:/bin",
      "export AWS_DEFAULT_REGION=\"${self.input.region}\"",
      "command -v aws >/dev/null 2>&1 || exit 0",
      "aws sts get-caller-identity >/dev/null 2>&1 || exit 0",
      "if aws eks describe-cluster --name \"${self.input.cluster_name}\" --region \"${self.input.region}\" >/dev/null 2>&1; then",
      "  if command -v eksctl >/dev/null 2>&1; then",
      "    if [ -f \"${self.input.eks_yaml}\" ]; then",
      "      eksctl delete cluster -f \"${self.input.eks_yaml}\" --disable-nodegroup-eviction --wait || eksctl delete cluster --name \"${self.input.cluster_name}\" --region \"${self.input.region}\" --disable-nodegroup-eviction --wait || true",
      "    else",
      "      eksctl delete cluster --name \"${self.input.cluster_name}\" --region \"${self.input.region}\" --disable-nodegroup-eviction --wait || true",
      "    fi",
      "  fi",
      "fi",
    ]

    connection {
      type     = "ssh"
      user     = "ec2-user"
      password = self.input.password
      host     = self.input.host
      timeout  = "15m"
    }
  }
}

# Uploads eks.yaml, configures AWS credentials, and creates the EKS cluster.
resource "terraform_data" "cluster_create" {
  triggers_replace = [
    aws_instance.workstation.id,
    filemd5("${path.module}/eks.yaml"),
  ]

  connection {
    type     = "ssh"
    user     = "ec2-user"
    password = var.ssh_password
    host     = aws_instance.workstation.public_ip
    timeout  = "15m"
  }

  provisioner "remote-exec" {
    inline = [
      "set -euo pipefail",
      "export PATH=$PATH:/usr/local/bin:/usr/bin:/bin",
      "exec > >(tee -a /var/log/tf-cluster-create.log) 2>&1",
      "set -x",
      "mkdir -p /home/ec2-user ~/.aws",
      "cloud-init status --wait --long || true",
      "command -v aws eksctl kubectl",
    ]
  }

  provisioner "file" {
    source      = "${path.module}/eks.yaml"
    destination = "/home/ec2-user/eks.yaml"
  }

  provisioner "remote-exec" {
    inline = [
      "set -euo pipefail",
      "export PATH=$PATH:/usr/local/bin:/usr/bin:/bin",
      "exec > >(tee -a /var/log/tf-cluster-create.log) 2>&1",
      "set -x",
      "printf '[default]\\naws_access_key_id = %s\\naws_secret_access_key = %s\\nregion = us-east-1\\n' '${local.aws_access_key}' '${local.aws_secret_key}' > ~/.aws/credentials",
      "chmod 600 ~/.aws/credentials",
      "aws sts get-caller-identity",
      "eksctl version && kubectl version --client",
      "eksctl create cluster -f /home/ec2-user/eks.yaml",
      "kubectl get nodes",
    ]
  }
}
