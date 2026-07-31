terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.117"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.29"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
  }

  # Remote state in Azure Blob Storage.
  # DO NOT hardcode access_key here — pass it as an environment variable:
  #   $env:ARM_ACCESS_KEY = "<storage-account-key>"
  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "tfstateaksproject" # <-- confirm this matches your real storage account
    container_name       = "tfstate"
    key                  = "electrogo-platform.tfstate"
  }
}

# Credentials read from environment variables — never hardcode here.
# Set these before running terraform:
#   $env:ARM_CLIENT_ID       = "<service-principal-app-id>"
#   $env:ARM_CLIENT_SECRET   = "<service-principal-secret>"
#   $env:ARM_TENANT_ID       = "<tenant-id>"
#   $env:ARM_SUBSCRIPTION_ID = "<subscription-id>"
provider "azurerm" {
  features {}
  skip_provider_registration = true

  # Credentials are read from environment variables by default.
  # Set these before running Terraform (example):
  #   $env:ARM_CLIENT_ID       = "<service-principal-app-id>"
  #   $env:ARM_CLIENT_SECRET   = "<service-principal-secret>"
  #   $env:ARM_TENANT_ID       = "<tenant-id>"
  #   $env:ARM_SUBSCRIPTION_ID = "<subscription-id>"
}

provider "kubernetes" {
  host                   = azurerm_kubernetes_cluster.aks.kube_config[0].host
  client_certificate     = base64decode(azurerm_kubernetes_cluster.aks.kube_config[0].client_certificate)
  client_key             = base64decode(azurerm_kubernetes_cluster.aks.kube_config[0].client_key)
  cluster_ca_certificate = base64decode(azurerm_kubernetes_cluster.aks.kube_config[0].cluster_ca_certificate)
}
