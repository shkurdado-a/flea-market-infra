# One overview dashboard for production: is the site up, is the server
# healthy, what do the application pods consume, what do they log.
#
# A dashboard is a grid 24 units wide; every panel has a position (x, y),
# a size (w, h) and a query. The helpers below keep the panel list short.

variable "logs_datasource_uid" {
  description = "Grafana data source that holds the logs sent by Alloy"
  type        = string
  default     = "grafanacloud-logs"
}

locals {
  metrics = { type = "prometheus", uid = var.metrics_datasource_uid }
  logs    = { type = "loki", uid = var.logs_datasource_uid }

  # Top row: one big number each. "steps" colour the number by its value.
  stats = [
    {
      title = "Site"
      query = "min(probe_success)"
      unit  = "none"
      steps = [{ color = "red", value = null }, { color = "green", value = 1 }]
      mappings = [{
        type = "value"
        options = {
          "0" = { text = "DOWN" }
          "1" = { text = "UP" }
        }
      }]
    },
    {
      title    = "Response time"
      query    = "max(probe_duration_seconds)"
      unit     = "s"
      steps    = [{ color = "green", value = null }, { color = "orange", value = 1 }, { color = "red", value = 3 }]
      mappings = []
    },
    {
      title    = "Last database backup"
      query    = "time() - max(barman_cloud_cloudnative_pg_io_last_available_backup_timestamp)"
      unit     = "s"
      steps    = [{ color = "green", value = null }, { color = "red", value = 26 * 3600 }]
      mappings = []
    },
    {
      title    = "Disk used"
      query    = "100 - min(node_filesystem_avail_bytes{mountpoint=\"/\"} / node_filesystem_size_bytes{mountpoint=\"/\"} * 100)"
      unit     = "percent"
      steps    = [{ color = "green", value = null }, { color = "orange", value = 70 }, { color = "red", value = 85 }]
      mappings = []
    },
    {
      title    = "Memory used"
      query    = "100 * (1 - sum(node_memory_MemAvailable_bytes) / sum(node_memory_MemTotal_bytes))"
      unit     = "percent"
      steps    = [{ color = "green", value = null }, { color = "orange", value = 80 }, { color = "red", value = 90 }]
      mappings = []
    },
    {
      title    = "Pod restarts, 24h"
      query    = "sum(increase(kube_pod_container_status_restarts_total[24h])) or vector(0)"
      unit     = "none"
      steps    = [{ color = "green", value = null }, { color = "orange", value = 30 }]
      mappings = []
    },
  ]

  # Below: lines over time, two per row.
  graphs = [
    {
      title  = "Server: processor"
      unit   = "percent"
      query  = "100 * (1 - avg(rate(node_cpu_seconds_total{mode=\"idle\"}[5m])))"
      legend = "used"
    },
    {
      title  = "Server: memory"
      unit   = "percent"
      query  = "100 * (1 - sum(node_memory_MemAvailable_bytes) / sum(node_memory_MemTotal_bytes))"
      legend = "used"
    },
    {
      title  = "Application pods: processor (cores)"
      unit   = "none"
      query  = "sum by (pod) (rate(container_cpu_usage_seconds_total{namespace=\"flea-market\", container!=\"\"}[5m]))"
      legend = "{{pod}}"
    },
    {
      title  = "Application pods: memory"
      unit   = "bytes"
      query  = "sum by (pod) (container_memory_working_set_bytes{namespace=\"flea-market\", container!=\"\"})"
      legend = "{{pod}}"
    },
    {
      title  = "Site: response time"
      unit   = "s"
      query  = "max(probe_duration_seconds)"
      legend = "gofly.click"
    },
    {
      title  = "Database: size"
      unit   = "bytes"
      query  = "max by (datname) (cnpg_pg_database_size_bytes{datname=\"flea\"})"
      legend = "{{datname}}"
    },
  ]

  stat_panels = [
    for i, p in local.stats : {
      type       = "stat"
      title      = p.title
      datasource = local.metrics
      gridPos    = { x = i * 4, y = 0, w = 4, h = 4 }
      targets    = [{ refId = "A", expr = p.query, instant = true }]
      options = {
        colorMode     = "background"
        graphMode     = "none"
        reduceOptions = { calcs = ["lastNotNull"] }
      }
      fieldConfig = {
        defaults = {
          unit       = p.unit
          decimals   = p.unit == "percent" ? 0 : null
          mappings   = p.mappings
          thresholds = { mode = "absolute", steps = p.steps }
        }
        overrides = []
      }
    }
  ]

  graph_panels = [
    for i, p in local.graphs : {
      type       = "timeseries"
      title      = p.title
      datasource = local.metrics
      gridPos    = { x = (i % 2) * 12, y = 4 + floor(i / 2) * 8, w = 12, h = 8 }
      targets    = [{ refId = "A", expr = p.query, legendFormat = p.legend }]
      options = {
        legend  = { displayMode = "list", placement = "bottom" }
        tooltip = { mode = "multi" }
      }
      fieldConfig = {
        defaults = {
          unit   = p.unit
          min    = 0
          max    = p.unit == "percent" ? 100 : null
          custom = { fillOpacity = 10, showPoints = "never" }
        }
        overrides = []
      }
    }
  ]

  log_panel = {
    type       = "logs"
    title      = "Application logs"
    datasource = local.logs
    gridPos    = { x = 0, y = 4 + ceil(length(local.graphs) / 2) * 8, w = 24, h = 12 }
    targets    = [{ refId = "A", expr = "{cluster=\"prod\", namespace=\"flea-market\"}" }]
    options = {
      showTime           = true
      wrapLogMessage     = true
      sortOrder          = "Descending"
      enableLogDetails   = true
      showCommonLabels   = false
      prettifyLogMessage = false
    }
  }
}

resource "grafana_dashboard" "overview" {
  folder    = grafana_folder.alerts.uid
  overwrite = true

  config_json = jsonencode({
    uid           = "flea-market-overview"
    title         = "flea-market: production overview"
    tags          = ["flea-market"]
    timezone      = "browser"
    schemaVersion = 41
    refresh       = "1m"
    time          = { from = "now-6h", to = "now" }
    panels        = concat(local.stat_panels, local.graph_panels, [local.log_panel])
  })
}

output "dashboard_url" {
  description = "Where to open the dashboard"
  value       = grafana_dashboard.overview.url
}
