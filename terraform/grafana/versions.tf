terraform {
  required_version = ">= 1.9"

  required_providers {
    grafana = {
      source  = "grafana/grafana"
      version = "~> 5.3"
    }
  }
}

provider "grafana" {
  url      = var.grafana_url
  auth     = var.grafana_token
  stack_id = var.grafana_stack_id
}
