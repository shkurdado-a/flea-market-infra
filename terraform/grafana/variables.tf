variable "grafana_url" {
  description = "Address of the Grafana Cloud stack; set in terraform.tfvars"
  type        = string
}

variable "grafana_stack_id" {
  description = "Numeric id of the Grafana Cloud stack; set in terraform.tfvars"
  type        = number
}

variable "grafana_token" {
  description = "Service account token with the Admin role; set in terraform.tfvars"
  type        = string
  sensitive   = true
}

variable "telegram_bot_token" {
  description = "Token of the Telegram bot that sends the alerts; set in terraform.tfvars"
  type        = string
  sensitive   = true
}

variable "telegram_chat_id" {
  description = "Telegram chat the alerts go to; set in terraform.tfvars"
  type        = string
}

variable "metrics_datasource_uid" {
  description = "Grafana data source that holds the metrics sent by Alloy"
  type        = string
  default     = "grafanacloud-prom"
}
