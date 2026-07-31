variable "resource_group_name" { type = string }
variable "location" { type = string }

variable "vnet_name" { type = string }
variable "vnet_address_space" { type = list(string) }

variable "public_subnet_name" { type = string }
variable "public_subnet_prefix" { type = list(string) }

variable "private_subnet_name" { type = string }
variable "private_subnet_prefix" { type = list(string) }

variable "aks_subnet_name" {
  type    = string
  default = "snet-electrogo-aks"
}
variable "aks_subnet_prefix" {
  type    = list(string)
  default = ["10.0.16.0/20"]
}

variable "agic_subnet_name" {
  type    = string
  default = "snet-electrogo-agic"
}
variable "agic_subnet_prefix" {
  type    = list(string)
  default = ["10.0.3.0/24"]
}

variable "tags" {
  type    = map(string)
  default = {}
}

# NOTE: VPN Gateway variables have been removed for free trial.
# Re-add them if you move to a paid subscription and need private access.
