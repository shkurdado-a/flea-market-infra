# Alerting for the production cluster, kept as code: who gets notified and
# which conditions count as a problem. The metrics themselves are sent by
# Alloy (platform/monitoring/alloy-config.yaml).

# ------------------------------------------------------------ who is notified

resource "grafana_apps_notifications_receiver_v1beta1" "telegram" {
  metadata {
    uid = "telegram"
  }

  spec {
    title = "telegram"

    telegram_v1 {
      uid     = "telegram"
      token   = var.telegram_bot_token
      chat_id = var.telegram_chat_id

      # One short line per alert instead of the default wall of text
      message = <<-EOT
        {{ range .Alerts }}{{ if eq .Status "firing" }}🔴{{ else }}🟢 Resolved:{{ end }} {{ .Annotations.summary }}
        {{ end }}
      EOT
    }
  }
}

# ------------------------------------------------------ what counts as a problem
# Each rule is a query that returns a number, a comparison with a threshold,
# and how long the condition must hold before a message is sent.

locals {
  rules = {
    site_down = {
      name      = "Site is down"
      summary   = "https://gofly.click does not respond"
      query     = "min(probe_success)"
      condition = "lt"
      threshold = 1
      for       = "2m"
    }
    server_silent = {
      name      = "Server is silent"
      summary   = "No metrics from the server: it is off or has no network"
      query     = "absent(node_boot_time_seconds)"
      condition = "gt"
      threshold = 0
      for       = "5m"
    }
    pod_restarting = {
      name      = "Pod keeps restarting"
      summary   = "Pod {{ $labels.namespace }}/{{ $labels.pod }} restarted more than twice in 30 minutes"
      query     = "max by (namespace, pod) (increase(kube_pod_container_status_restarts_total[30m]))"
      condition = "gt"
      threshold = 2
      for       = "0s"
    }
    disk_filling = {
      name      = "Disk is filling up"
      summary   = "Less than 15% free space left on {{ $labels.mountpoint }}"
      query     = "min by (mountpoint) (node_filesystem_avail_bytes / node_filesystem_size_bytes * 100)"
      condition = "lt"
      threshold = 15
      for       = "10m"
    }
    backup_stale = {
      name      = "Database backup is stale"
      summary   = "The last successful database backup is older than 26 hours"
      query     = "time() - max(barman_cloud_cloudnative_pg_io_last_available_backup_timestamp)"
      condition = "gt"
      threshold = 26 * 3600
      for       = "10m"
    }
  }
}

resource "grafana_folder" "alerts" {
  title = "flea-market"
}

resource "grafana_rule_group" "prod" {
  name             = "prod"
  folder_uid       = grafana_folder.alerts.uid
  interval_seconds = 60

  dynamic "rule" {
    for_each = local.rules

    content {
      name      = rule.value.name
      for       = rule.value.for
      condition = "threshold"

      # A missing answer is not a problem by itself: a dead server is caught
      # by the "Server is silent" rule, which returns a value exactly then
      no_data_state  = "OK"
      exec_err_state = "KeepLast"

      annotations = {
        summary = rule.value.summary
      }

      # The query: one number per series, as of now
      data {
        ref_id         = "query"
        datasource_uid = var.metrics_datasource_uid

        relative_time_range {
          from = 600
          to   = 0
        }

        model = jsonencode({
          refId   = "query"
          expr    = rule.value.query
          instant = true
        })
      }

      # The comparison with the threshold
      data {
        ref_id         = "threshold"
        datasource_uid = "__expr__"

        relative_time_range {
          from = 0
          to   = 0
        }

        model = jsonencode({
          refId      = "threshold"
          type       = "threshold"
          expression = "query"
          conditions = [{
            evaluator = {
              type   = rule.value.condition
              params = [rule.value.threshold]
            }
          }]
        })
      }

      notification_settings {
        contact_point = grafana_apps_notifications_receiver_v1beta1.telegram.spec.title
        # Remind about a problem that is still there once every 4 hours
        repeat_interval = "4h"
      }
    }
  }
}
