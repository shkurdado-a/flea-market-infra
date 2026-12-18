output "address" {
  description = "Address of the server in the libvirt network"
  value       = var.ip_address
}

output "ssh" {
  description = "Command to log in to the server"
  value       = "ssh ${var.ssh_user}@${var.ip_address}"
}

output "kubeconfig" {
  description = "Path of the kubeconfig for the cluster on the server"
  value       = abspath(local.kubeconfig)
}
