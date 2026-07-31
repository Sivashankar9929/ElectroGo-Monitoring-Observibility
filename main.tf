resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ── Network — one VNet shared by AKS and MySQL ────────────────────────────────
module "network" {
  source = "./modules/network"

  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  vnet_name             = var.vnet_name
  vnet_address_space    = var.vnet_address_space
  public_subnet_name    = var.public_subnet_name
  public_subnet_prefix  = var.public_subnet_prefix
  private_subnet_name   = var.private_subnet_name
  private_subnet_prefix = var.private_subnet_prefix
  tags                  = var.tags
}

# ── Database — private, VNet-integrated MySQL Flexible Server ────────────────
module "database" {
  source = "./modules/database"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  server_name         = var.mysql_server_name
  admin_username      = var.mysql_admin_username
  admin_password      = var.mysql_admin_password
  mysql_version       = var.mysql_version
  sku_name            = var.mysql_sku_name
  storage_size_gb     = var.mysql_storage_size_gb
  database_name       = var.mysql_database_name
  delegated_subnet_id = module.network.private_subnet_id
  vnet_id             = module.network.vnet_id
  tags                = var.tags

  depends_on = [module.network]
}

# Azure RBAC role assignments can take 30-90s to propagate. AKS creation
# fails intermittently if it starts immediately after the Network
# Contributor grant on the AKS subnet (see modules/network/main.tf).
resource "time_sleep" "wait_for_rbac_propagation" {
  depends_on      = [module.network]
  create_duration = "90s"
}

# ── NOTE: VPN Gateway and Private DNS A records removed for free trial ────────
# The app is now accessed via the public LoadBalancer IP assigned by Azure.
# Run: kubectl get svc electrogo-loadbalancer -n prod
# to get the public IP after deployment.
