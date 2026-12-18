variable "cloudflare_api_token" {
  description = "API token with Cloudflare Tunnel: Edit, DNS: Edit and Zone: Read; set in terraform.tfvars"
  type        = string
  sensitive   = true
}

variable "zone" {
  description = "Domain managed in Cloudflare"
  type        = string
  default     = "gofly.click"
}

variable "hostnames" {
  description = "Public host names routed through the tunnel to the cluster"
  type        = list(string)
  default     = ["gofly.click"]
}

variable "origin" {
  description = "In-cluster address the tunnel forwards requests to: the ingress controller"
  type        = string
  default     = "http://traefik.kube-system.svc.cluster.local:80"
}
