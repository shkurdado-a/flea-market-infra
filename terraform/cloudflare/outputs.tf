output "tunnel_id" {
  description = "Identifier of the tunnel"
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

output "tunnel_token" {
  description = "Token for cloudflared; goes into a Kubernetes Secret, never into git"
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.this.token
  sensitive   = true
}

output "urls" {
  description = "Public addresses served through the tunnel"
  value       = [for hostname in var.hostnames : "https://${hostname}"]
}
