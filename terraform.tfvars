# terraform.tfvars — FREE TRIAL VERSION
# ─────────────────────────────────────────────────────────────────────────────
# GITIGNORED — never commit this file (contains the MySQL password).
# Commit terraform.tfvars.example instead.
#
# SECURITY: To avoid the plain-text password, use instead:
#   $env:TF_VAR_mysql_admin_password = "S3cure!DbP@ss2026"
# ─────────────────────────────────────────────────────────────────────────────

resource_group_name = "rg-electrogo-platform"
location            = "australiaeast"

vnet_name             = "vnet-electrogo"
vnet_address_space    = ["10.0.0.0/16"]
public_subnet_name    = "snet-electrogo-public"
public_subnet_prefix  = ["10.0.1.0/24"]
private_subnet_name   = "snet-electrogo-private"
private_subnet_prefix = ["10.0.2.0/24"]

cluster_name       = "aks-electrogo"
dns_prefix         = "electrogo"
kubernetes_version = "" # Let Azure pick the latest stable version
system_node_count  = 1

# ── FREE TRIAL VM SIZES ───────────────────────────────────────────────────────
# Standard_D2as_v4:   2 vCPU, 8GB RAM — ~$65/month (cheapest non-B system pool VM)
# Standard_B2s_v2:    2 vCPU, 4GB RAM — ~$30/month (cheap burstable for app pods)
system_node_vm_size = "Standard_D2as_v4"
user_node_vm_size   = "Standard_B2s_v2"

enable_agic = false # Keep false — not needed for free trial

create_acr              = false
acr_name                = "electrogoacr"      # existing ACR name from your rg-tfstate resource group
acr_resource_group_name = "rg-tfstate"        # existing ACR resource group

mysql_server_name     = "mysql-electrogo-prod"
mysql_admin_username  = "dbadmin"
mysql_admin_password  = "S3cure!DbP@ss2026" # move to TF_VAR_mysql_admin_password env var
mysql_version         = "8.0.21"
mysql_sku_name        = "B_Standard_B1ms" # cheapest MySQL SKU
mysql_storage_size_gb = 20
mysql_database_name   = "electrogo"

# Phase 6b — Monitoring & Observability
log_analytics_workspace_name = "log-electrogo-prod"
log_analytics_retention_days = 30
app_insights_name            = "appi-electrogo-prod"
action_group_name            = "ag-electrogo-oncall"
action_group_short_name      = "electrogoops"
alert_email_address          = "sivashankar9929@gmail.com"
alert_sms_number             = "9392485310"
alert_sms_country_code       = "91"
teams_webhook_url            = ""

# ── REMOVED FOR FREE TRIAL ────────────────────────────────────────────────────
# VPN Gateway        (~$150/month) — removed, saves most of the budget
# Private DNS zone   (electrogo.internal) — removed, use public IP instead
# aks_lb_private_ip  — removed, Azure auto-assigns public IP
# nginx_ingress_ip   — removed, NGINX ingress gets public IP from Azure
