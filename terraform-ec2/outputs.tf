output "instance_public_ip" {
  description = "Public IP address of the EC2 server"
  value       = aws_instance.web_server.public_ip
}

output "inventory_file" {
  description = "Generated Ansible inventory for this project"
  value       = abspath(local_file.tf_inventory.filename)
}

resource "local_file" "tf_inventory" {
  content = <<-EOT
    [ec2]
    ${aws_instance.web_server.public_ip} ansible_user=ubuntu ansible_ssh_private_key_file=${jsonencode(abspath(local_sensitive_file.private_key.filename))}

    [ec2:vars]
    project_name=${var.project_name}
  EOT

  filename = "${path.module}/../ansible_ec2/inventory-${var.project_name}.ini"
}
