output "vnet_id" { value = azurerm_virtual_network.this.id }
output "vnet_name" { value = azurerm_virtual_network.this.name }
output "public_subnet_id" { value = azurerm_subnet.public.id }
output "private_subnet_id" { value = azurerm_subnet.private.id }
output "aks_subnet_id" { value = azurerm_subnet.aks.id }
output "agic_subnet_id" { value = azurerm_subnet.agic.id }
output "nsg_public_id" { value = azurerm_network_security_group.public.id }
output "nsg_private_id" { value = azurerm_network_security_group.private.id }

output "aks_identity_id" { value = azurerm_user_assigned_identity.aks.id }
output "aks_identity_principal_id" { value = azurerm_user_assigned_identity.aks.principal_id }
output "aks_identity_client_id" { value = azurerm_user_assigned_identity.aks.client_id }

# NOTE: private_dns_zone outputs removed — electrogo.internal DNS zone removed for free trial.
# MySQL still has its own private DNS zone (managed inside modules/database/main.tf).
