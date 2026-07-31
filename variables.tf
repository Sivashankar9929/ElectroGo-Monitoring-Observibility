# ── General ───────────────────────────────────────────────────────────────────

variable "resource_group_name" {
  type    = string
  default = "rg-electrogo-platform"
}

variable "location" {
  type    = string
  default = "australiaeast"
}

variable "tags" {
  type = map(string)
  default = {
    environment = "prod"
    project     = "electrogo"
    managed_by  = "terraform"
  }
}

# ── Networking ────────────────────────────────────────────────────────────────

variable "vnet_name" {
  type    = string
  default = "vnet-electrogo"
}

variable "vnet_address_space" {
  type    = list(string)
  default = ["10.0.0.0/16"]
}

variable "public_subnet_name" {
  type    = string
  default = "snet-electrogo-public"
}

variable "public_subnet_prefix" {
  type    = list(string)
  default = ["10.0.1.0/24"]
}

variable "private_subnet_name" {
  type    = string
  default = "snet-electrogo-private"
}

variable "private_subnet_prefix" {
  type    = list(string)
  default = ["10.0.2.0/24"]
}

# ── AKS ───────────────────────────────────────────────────────────────────────

variable "cluster_name" {
  type    = string
  default = "aks-electrogo"
}

variable "dns_prefix" {
  type    = string
  default = "electrogo"
}

variable "kubernetes_version" {
  type    = string
  default = "" # leave empty to let Azure pick a supported version in the region
}

variable "system_node_count" {
  type    = number
  default = 1
}

variable "system_node_vm_size" {
  description = "System pool VM size — must NOT be B-series (Azure blocks B-series for system pools). Free trial: Standard_D2as_v4 is cheaper than D2s_v3."
  type        = string
  default     = "Standard_D2as_v4"
}

variable "user_node_vm_size" {
  description = "User pool VM size — B-series allowed. Free trial: Standard_B2s is cheaper."
  type        = string
  default     = "Standard_B2s"
}

variable "enable_agic" {
  description = "Set true only after the Application Gateway has been created (not used in free trial)."
  type        = bool
  default     = false
}

variable "agic_gateway_name" {
  type    = string
  default = "agw-electrogo"
}

# ── ACR ─────────────────────────────────────────────────────────────────────

variable "create_acr" {
  description = "Set to true to create a new ACR in the same resource group; set false to use an existing ACR."
  type        = bool
  default     = true
}

variable "acr_name" {
  type    = string
  default = "electrogoacr20250630"
}

variable "acr_resource_group_name" {
  type    = string
  default = "electrogo-rg"
}

# ── Database ──────────────────────────────────────────────────────────────────

variable "mysql_server_name" {
  type    = string
  default = "mysql-electrogo-prod"
}

variable "mysql_admin_username" {
  type    = string
  default = "dbadmin"
}

variable "mysql_admin_password" {
  type      = string
  sensitive = true
  validation {
    condition     = length(var.mysql_admin_password) >= 12
    error_message = "mysql_admin_password must be at least 12 characters."
  }
}

variable "mysql_version" {
  type    = string
  default = "8.0.21"
}

variable "mysql_sku_name" {
  type    = string
  default = "B_Standard_B1ms"
}

variable "mysql_storage_size_gb" {
  type    = number
  default = 20
}

variable "mysql_database_name" {
  type    = string
  default = "electrogo"
}

# NOTE: aks_lb_private_ip, nginx_ingress_private_ip, and all VPN variables
# have been removed. The app uses a public LoadBalancer IP assigned by Azure.
# ── Phase 6b: Monitoring & Observability ──────────────────────────────────────

variable "log_analytics_workspace_name" {
  type        = string
  description = "Log Analytics Workspace that Container Insights, App Insights, and KQL alerts all read from."
  default     = "log-electrogo-prod"
}

variable "log_analytics_retention_days" {
  type        = number
  description = "How long logs/metrics are retained. 30 days is the free tier; raise for prod compliance needs."
  default     = 30
}

variable "app_insights_name" {
  type    = string
  default = "appi-electrogo-prod"
}

variable "action_group_name" {
  type    = string
  default = "ag-electrogo-oncall"
}

variable "action_group_short_name" {
  type        = string
  description = "Max 12 characters — shows on SMS/notifications."
  default     = "electrogoops"
}

variable "alert_email_address" {
  type        = string
  description = "Email to receive Azure Monitor alerts. Leave empty string to skip the email receiver."
  default     = ""
}

variable "alert_sms_number" {
  type        = string
  description = "Phone number (digits only, no country code) to receive SMS alerts. Leave empty string to skip."
  default     = ""
}

variable "alert_sms_country_code" {
  type    = string
  default = "91"
}

variable "teams_webhook_url" {
  type        = string
  description = "Incoming Webhook URL from a Teams channel connector. Leave empty string to skip."
  default     = ""
  sensitive   = true
}

variable "enable_db_connection_alert" {
  description = "Set to true to create the App Insights DB connection failure alert. Disable if the alert query does not match your App Insights schema."
  type        = bool
  default     = false
}
