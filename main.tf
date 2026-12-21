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

##############################################################
resource "aws_security_group" "workstation" {
  name        = local.common_tags.Name
  description = "eksctl workstation"

  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.my_ip]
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
  ami                         = local.ami_id
  instance_type               = var.instance_type
  vpc_security_group_ids      = [aws_security_group.workstation.id]
  associate_public_ip_address = true # SSH needs a public IP every time

  # installs docker, aws cli, kubectl, eksctl (versions come from eks.yaml / variables)
  user_data = templatefile("${path.module}/workstation.sh", {
    eksctl_version = var.eksctl_version
    kubectl_minor  = local.k8s_version
  })
  user_data_replace_on_change = true

  root_block_device {
    volume_type = "gp3"
    volume_size = 50
    tags        = local.common_tags
  }

  tags = local.common_tags
}

# Deletes the EKS cluster BEFORE the workstation is terminated.
# It depends on the instance, so on "terraform destroy" this is destroyed first,
# while the workstation (with eksctl + credentials) still exists.
# Kept separate from cluster_create so it still runs even if creation failed.
#
# triggers_replace on the instance id: if the workstation is ever REPLACED
# (e.g. workstation.sh edited -> user_data_replace_on_change), this also runs
# first, so the cluster is never orphaned.
resource "terraform_data" "cluster_delete" {
  triggers_replace = [
    aws_instance.workstation.id,
    filemd5("${path.module}/eks.yaml"),
  ]

  input = {
    host         = aws_instance.workstation.public_ip
    user         = local.ssh_user
    password     = var.ssh_password
    cluster_name = local.cluster_name
    region       = local.cluster_region
  }

  provisioner "remote-exec" {
    when = destroy
    inline = [
      "set -e",
      # exists -> strict delete (failure stops destroy, workstation is kept)
      # not found (creation failed / already gone) -> best-effort cleanup of leftover stacks
      "if eksctl get cluster --name ${self.input.cluster_name} --region ${self.input.region} >/dev/null 2>&1; then eksctl delete cluster --name ${self.input.cluster_name} --region ${self.input.region} --disable-nodegroup-eviction --wait; else echo 'cluster not found, cleaning leftovers'; eksctl delete cluster --name ${self.input.cluster_name} --region ${self.input.region} --wait || true; fi",
    ]

    connection {
      type     = "ssh"
      user     = self.input.user
      password = self.input.password
      host     = self.input.host
      timeout  = "5m"
    }
  }
}

# Configures AWS credentials and creates the EKS (spot) cluster from eks.yaml
resource "terraform_data" "cluster_create" {
  depends_on = [terraform_data.cluster_delete]

  # re-run when eks.yaml changes or the workstation is replaced
  triggers_replace = [
    aws_instance.workstation.id,
    filemd5("${path.module}/eks.yaml"),
  ]

  connection {
    type     = "ssh"
    user     = local.ssh_user
    password = var.ssh_password
    host     = aws_instance.workstation.public_ip
    timeout  = "5m"
  }

  provisioner "file" {
    source      = "${path.module}/eks.yaml"
    destination = local.eks_yaml
  }

  provisioner "remote-exec" {
    inline = compact([
      "set -e",
      "echo 'waiting for user_data (tool installation) to finish...'",
      "sudo cloud-init status --wait > /dev/null || { sudo cloud-init status --long; echo 'user_data FAILED, see /var/log/cloud-init-output.log'; exit 1; }",
      "aws configure set aws_access_key_id ${local.aws_access_key}",
      "aws configure set aws_secret_access_key ${local.aws_secret_key}",
      local.aws_session_token != null ? "aws configure set aws_session_token ${local.aws_session_token}" : "",
      "aws configure set region ${local.cluster_region}",
      "aws sts get-caller-identity",
      "(eksctl version; kubectl version --client; docker --version) || true", # info only, does not stop the run
      # idempotent: skip if it exists; otherwise clear half-created stacks from a failed run, then create
      "if eksctl get cluster --name ${local.cluster_name} --region ${local.cluster_region} >/dev/null 2>&1; then echo 'cluster already exists, skipping create'; else eksctl delete cluster --name ${local.cluster_name} --region ${local.cluster_region} --wait >/dev/null 2>&1 || true; eksctl create cluster -f ${local.eks_yaml}; fi",
      "aws eks update-kubeconfig --name ${local.cluster_name} --region ${local.cluster_region}",
      "kubectl get nodes",
    ])
  }
}
