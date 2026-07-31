data "azurerm_client_config" "current" {}

resource "random_string" "kv_suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_key_vault" "main" {
  name                = "kv-electrogo-${random_string.kv_suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  enable_rbac_authorization = true
  tags                      = var.tags
}

# Lets whoever/whatever is running `terraform apply` create secrets.
resource "azurerm_role_assignment" "deployer_kv_secrets_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Lets AKS's Key Vault Secrets Provider (CSI driver) add-on READ secrets.
resource "azurerm_role_assignment" "csi_kv_secrets_user" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_kubernetes_cluster.aks.key_vault_secrets_provider[0].secret_identity[0].object_id
}

# RBAC propagation buffer before Terraform tries to write the secret.
resource "time_sleep" "wait_for_kv_rbac" {
  depends_on      = [azurerm_role_assignment.deployer_kv_secrets_officer]
  create_duration = "60s"
}

resource "azurerm_key_vault_secret" "db_connection_string" {
  name         = "db-connection-string"
  value        = "Server=${module.database.fqdn};Port=3306;Database=${module.database.database_name};Uid=${var.mysql_admin_username};Pwd=${var.mysql_admin_password};SslMode=Required;"
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [time_sleep.wait_for_kv_rbac]
}

output "key_vault_name" { value = azurerm_key_vault.main.name }
output "key_vault_secrets_provider_client_id" {
  value = azurerm_kubernetes_cluster.aks.key_vault_secrets_provider[0].secret_identity[0].client_id
}
