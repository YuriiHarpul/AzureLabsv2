terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  tags = {
    Environment = "Lab09b"
    Project     = "ACI"
  }
}

resource "azurerm_resource_group" "rg" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

resource "random_string" "dns" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_container_group" "aci" {
  name                = var.container_group_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  ip_address_type     = "Public"
  dns_name_label      = "az104-c1-${random_string.dns.result}"
  os_type             = "Linux"
  tags                = local.tags

  container {
    name   = "aci-helloworld"
    image  = var.image_name
    cpu    = "1"
    memory = "1.5"

    ports {
      port     = 80
      protocol = "TCP"
    }
  }
}

output "container_fqdn" {
  value = "http://${azurerm_container_group.aci.fqdn}"
  description = "URL-адреса вашого контейнера"
}
