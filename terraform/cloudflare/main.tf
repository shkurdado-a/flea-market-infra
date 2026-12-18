# Publishes the cluster on the internet without a public IP address.
# cloudflared, running inside the cluster, opens an outbound connection to
# Cloudflare; Cloudflare terminates TLS and sends requests down that tunnel.

data "cloudflare_zone" "this" {
  filter = {
    name = var.zone
  }
}

locals {
  account_id = data.cloudflare_zone.this.account.id
  zone_id    = data.cloudflare_zone.this.zone_id
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "this" {
  account_id = local.account_id
  name       = "flea-market"
  # Routing rules live in Cloudflare (below), not in a file next to cloudflared
  config_src = "cloudflare"
}

# What the tunnel does with a request: known host names go to the ingress
# controller, anything else gets a 404.
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "this" {
  account_id = local.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id

  config = {
    ingress = concat(
      [for hostname in var.hostnames : {
        hostname = hostname
        service  = var.origin
      }],
      [{
        service = "http_status:404"
      }],
    )
  }
}

# Each host name points at the tunnel; "proxied" puts Cloudflare in front
resource "cloudflare_dns_record" "tunnel" {
  for_each = toset(var.hostnames)

  zone_id = local.zone_id
  name    = each.value
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
  comment = "Managed by Terraform: flea-market tunnel"
}

# The credential cloudflared uses to connect as this tunnel
data "cloudflare_zero_trust_tunnel_cloudflared_token" "this" {
  account_id = local.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
}
