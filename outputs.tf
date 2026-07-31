output "aks_cluster_name" { value = azurerm_kubernetes_cluster.aks.name }
output "aks_resource_group" { value = azurerm_resource_group.main.name }
output "aks_node_resource_group" { value = azurerm_kubernetes_cluster.aks.node_resource_group }

output "aks_kube_config_host" {
  value     = azurerm_kubernetes_cluster.aks.kube_config[0].host
  sensitive = true
}

output "oidc_issuer_url" { value = azurerm_kubernetes_cluster.aks.oidc_issuer_url }

output "mysql_fqdn" { value = module.database.fqdn }
output "mysql_database_name" { value = module.database.database_name }

output "agic_subnet_id" { value = module.network.agic_subnet_id }
output "vnet_id" { value = module.network.vnet_id }

# ── HOW TO ACCESS YOUR APP (free trial) ──────────────────────────────────────
# After deploying the Helm chart, run:
#   kubectl get svc electrogo-loadbalancer -n prod
# The EXTERNAL-IP column shows the public IP Azure assigned.
# Access your app at: http://<EXTERNAL-IP>
#
# Or via NGINX Ingress:
#   kubectl get svc -n ingress-nginx ingress-nginx-controller
# The EXTERNAL-IP there is your ingress entry point.
# ─────────────────────────────────────────────────────────────────────────────

# NOTE: private_dns_zone_name, aks_app_dns_name, ingress_dns_name outputs
# have been removed — electrogo.internal Private DNS zone no longer exists.
