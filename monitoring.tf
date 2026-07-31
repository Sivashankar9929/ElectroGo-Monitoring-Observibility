# ─────────────────────────────────────────────────────────────────────────────
# Phase 6b — Monitoring & Observability
# Log Analytics · Container Insights · Application Insights · Alerts · Action Groups
# ─────────────────────────────────────────────────────────────────────────────

# ── Log Analytics Workspace — backbone for Container Insights + KQL queries ───
resource "azurerm_log_analytics_workspace" "main" {
  name                = var.log_analytics_workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days
  tags                = var.tags
}

# ── Container Insights — enabled via the oms_agent block added to the AKS
# resource itself in aks.tf (see the `oms_agent {}` block there). This is the
# modern path Azure recommends over the legacy azurerm_log_analytics_solution
# ("ContainerInsights" gallery solution), which Microsoft has deprecated.

# Diagnostic setting: ships control-plane logs (kube-apiserver, kube-audit, etc.)
# to the same workspace so they sit alongside container/pod logs for KQL joins.
resource "azurerm_monitor_diagnostic_setting" "aks_diagnostics" {
  name                       = "diag-aks-electrogo"
  target_resource_id         = azurerm_kubernetes_cluster.aks.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "kube-apiserver"
  }
  enabled_log {
    category = "kube-controller-manager"
  }
  enabled_log {
    category = "kube-scheduler"
  }
  enabled_log {
    category = "kube-audit"
  }
  enabled_log {
    category = "guard"
  }

  metric {
    category = "AllMetrics"
  }
}

# Lets the Container Insights add-on identity publish the custom metrics it
# collects (used by the CPU/memory alerts above) back up to Azure Monitor.
resource "azurerm_role_assignment" "omsagent_metrics_publisher" {
  scope                = azurerm_kubernetes_cluster.aks.id
  role_definition_name = "Monitoring Metrics Publisher"
  principal_id         = azurerm_kubernetes_cluster.aks.oms_agent[0].oms_agent_identity[0].object_id
}

# ── Application Insights — APM: request tracing, dependency maps, exceptions ──
resource "azurerm_application_insights" "main" {
  name                = var.app_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = var.tags
}

# App Insights connection string delivered to the pod the same way the DB
# connection string already is — via Key Vault + the CSI driver, no plaintext
# in values.yaml or the deployment manifest.
resource "azurerm_key_vault_secret" "app_insights_connection_string" {
  name         = "app-insights-connection-string"
  value        = azurerm_application_insights.main.connection_string
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [time_sleep.wait_for_kv_rbac]
}

# ── Action Group — where alerts get sent (email / SMS / Teams webhook) ────────
resource "azurerm_monitor_action_group" "main" {
  name                = var.action_group_name
  resource_group_name = azurerm_resource_group.main.name
  short_name          = var.action_group_short_name
  tags                = var.tags

  dynamic "email_receiver" {
    for_each = var.alert_email_address != "" ? [1] : []
    content {
      name                    = "email-oncall"
      email_address           = var.alert_email_address
      use_common_alert_schema = true
    }
  }

  dynamic "sms_receiver" {
    for_each = var.alert_sms_number != "" ? [1] : []
    content {
      name         = "sms-oncall"
      country_code = var.alert_sms_country_code
      phone_number = var.alert_sms_number
    }
  }

  # Teams: create an Incoming Webhook connector on the target channel first,
  # then paste the URL into terraform.tfvars as teams_webhook_url.
  dynamic "webhook_receiver" {
    for_each = var.teams_webhook_url != "" ? [1] : []
    content {
      name                    = "teams-webhook"
      service_uri             = var.teams_webhook_url
      use_common_alert_schema = true
    }
  }
}

# ── Metric Alert: node/pod CPU > 80% ──────────────────────────────────────────
resource "azurerm_monitor_metric_alert" "cpu_high" {
  name                = "alert-electrogo-cpu-high"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_kubernetes_cluster.aks.id]
  description         = "Fires when average node CPU usage exceeds 80% for 5 minutes."
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.ContainerService/managedClusters"
    metric_name      = "node_cpu_usage_percentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  tags = var.tags
}

# ── Metric Alert: memory > 80% (bundled in with CPU per the objectives, kept
# separate so each can be tuned/disabled independently) ───────────────────────
resource "azurerm_monitor_metric_alert" "memory_high" {
  name                = "alert-electrogo-memory-high"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_kubernetes_cluster.aks.id]
  description         = "Fires when average node memory usage (working set) exceeds 80% for 5 minutes."
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.ContainerService/managedClusters"
    metric_name      = "node_memory_working_set_percentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  tags = var.tags
}

# ── Log Alert: pod restarts > 3 within 15 minutes ─────────────────────────────
# Container Insights writes pod restart counts to KubePodInventory. A scheduled
# query rule is the correct alert type here — pod restarts aren't exposed as a
# platform metric, they're a log-based signal.
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "pod_restarts" {
  name                 = "alert-electrogo-pod-restarts"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  evaluation_frequency = "PT5M"
  window_duration      = "PT15M"
  scopes               = [azurerm_log_analytics_workspace.main.id]
  severity             = 1
  description          = "Fires when any pod in the prod namespace restarts more than 3 times in 15 minutes."

  criteria {
    query = <<-QUERY
      KubePodInventory
      | where Namespace == "prod"
      | summarize RestartCount = max(PodRestartCount) by Name, bin(TimeGenerated, 5m)
      | where RestartCount > 3
    QUERY

    time_aggregation_method = "Count"
    threshold               = 0
    operator                = "GreaterThan"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.main.id]
  }

  tags = var.tags
}

# ── Log Alert: DB connection failures (MySQL exceptions surfaced via App
# Insights, or nginx/app 5xx as a proxy signal if App Insights ingestion lags) ─
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "db_connection_failures" {
  count                = var.enable_db_connection_alert ? 1 : 0
  name                 = "alert-electrogo-db-connection-failures"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  evaluation_frequency = "PT5M"
  window_duration      = "PT15M"
  scopes               = [azurerm_application_insights.main.id]
  severity             = 1
  description          = "Fires when the app logs 3+ MySQL/DB connection exceptions in 15 minutes."

  criteria {
    query = <<-QUERY
      AppExceptions
      | where OuterMessage has_any ("MySqlException", "Unable to connect", "Access denied", "Connection refused")
      | summarize FailureCount = count() by bin(TimeGenerated, 5m)
      | where FailureCount >= 3
    QUERY

    time_aggregation_method = "Count"
    threshold               = 0
    operator                = "GreaterThan"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.main.id]
  }

  tags = var.tags
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "log_analytics_workspace_id" { value = azurerm_log_analytics_workspace.main.workspace_id }
output "log_analytics_workspace_name" { value = azurerm_log_analytics_workspace.main.name }
output "app_insights_connection_string" {
  value     = azurerm_application_insights.main.connection_string
  sensitive = true
}
output "app_insights_instrumentation_key" {
  value     = azurerm_application_insights.main.instrumentation_key
  sensitive = true
}
output "action_group_id" { value = azurerm_monitor_action_group.main.id }
