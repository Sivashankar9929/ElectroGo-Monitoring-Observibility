resource "azurerm_kubernetes_cluster" "aks" {
  name                = var.cluster_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = var.dns_prefix
  kubernetes_version  = var.kubernetes_version != "" ? var.kubernetes_version : null

  default_node_pool {
    name                = "systempool"
    vm_size             = var.system_node_vm_size # must NOT be B-series — Azure blocks B-series for system pools
    os_disk_size_gb     = 30
    os_sku              = "Ubuntu"
    type                = "VirtualMachineScaleSets"
    enable_auto_scaling = true
    # node_count must be null when enable_auto_scaling = true
    node_count     = null
    min_count      = 1
    max_count      = 2                            # FREE TRIAL: capped at 2 to control cost
    vnet_subnet_id = module.network.aks_subnet_id # custom subnet — shares the VNet with MySQL

    upgrade_settings {
      max_surge = "33%"
    }
  }

  # User-assigned identity — required because we're joining a custom subnet.
  # This identity was granted Network Contributor on that subnet in
  # modules/network/main.tf, BEFORE the cluster is created.
  identity {
    type         = "UserAssigned"
    identity_ids = [module.network.aks_identity_id]
  }

  network_profile {
    network_plugin    = "azure"
    network_policy    = "azure"
    load_balancer_sku = "standard"
    service_cidr      = "10.240.0.0/16"
    dns_service_ip    = "10.240.0.10"
  }

  key_vault_secrets_provider {
    secret_rotation_enabled  = true
    secret_rotation_interval = "2m"
  }

  oidc_issuer_enabled       = true
  workload_identity_enabled = true

  # ── Phase 6b: Container Insights ──────────────────────────────────────────
  # Ships node/pod/container metrics + logs to the Log Analytics workspace
  # defined in monitoring.tf. Shows up in the Portal under
  # AKS cluster → Monitoring → Insights.
  oms_agent {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  }

  # AGIC add-on — only wired up once var.enable_agic = true.
  # On the FIRST apply, leave this false; the cluster must exist before
  # the Application Gateway can be created in the agic subnet (Pass 2).
  dynamic "ingress_application_gateway" {
    for_each = var.enable_agic ? [1] : []
    content {
      gateway_id = data.azurerm_application_gateway.agw[0].id
    }
  }

  tags = var.tags

  depends_on = [time_sleep.wait_for_rbac_propagation]
}

# Separate node pool for application workloads
resource "azurerm_kubernetes_cluster_node_pool" "userpool" {
  name                  = "userpool"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks.id
  vm_size               = var.user_node_vm_size
  os_sku                = "Ubuntu"
  enable_auto_scaling   = true
  # node_count must be null when enable_auto_scaling = true
  node_count     = null
  min_count      = 1
  max_count      = 2
  mode           = "User"
  vnet_subnet_id = module.network.aks_subnet_id

  upgrade_settings {
    max_surge = "33%"
  }
}

