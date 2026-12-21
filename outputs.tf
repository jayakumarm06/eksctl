# output "workstation_public_ip" {
#   value = aws_instance.workstation.public_ip
# }

# output "ssh_command" {
#   value = "ssh ec2-user@${aws_instance.workstation.public_ip}"
# }
##############################################################

output "workstation_public_ip" {
  value = aws_instance.workstation.public_ip
}

output "ssh_command" {
  value = "ssh ${local.ssh_user}@${aws_instance.workstation.public_ip}"
}

output "cluster_name" {
  value = local.cluster_name
}

output "ssh_allowed_from" {
  value = local.my_ip
}
