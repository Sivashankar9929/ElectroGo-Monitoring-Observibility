# ---------------------------------------------------------------------
# AGIC (Application Gateway Ingress Controller) wiring.
#
# NOT the active ingress path in this environment — Application Gateway
# needs a public frontend IP by default, which this subscription/tenant
# restricts. NGINX Ingress (internal, fixed private IP) is used instead —
# see k8s/base/ingress.yaml and Section 14 of the runbook.
#
# Kept here, inert (enable_agic stays false), in case you move to an
# environment without the public IP restriction and want AGIC back.
# Prerequisite if you do: create the Application Gateway manually in the
# Portal, INSIDE module.network's agic subnet (see outputs.tf for its ID),
# named to match var.agic_gateway_name, BEFORE setting enable_agic = true.
# ---------------------------------------------------------------------

data "azurerm_application_gateway" "agw" {
  count               = var.enable_agic ? 1 : 0
  name                = var.agic_gateway_name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_role_assignment" "agic_contributor" {
  count                = var.enable_agic ? 1 : 0
  principal_id         = azurerm_kubernetes_cluster.aks.ingress_application_gateway[0].ingress_application_gateway_identity[0].object_id
  role_definition_name = "Contributor"
  scope                = azurerm_resource_group.main.id
}
