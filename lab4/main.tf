terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  common_tags = {
    Environment = "Lab"
    Project     = "Network-Infrastructure"
    ManagedBy   = "Terraform"
  }
}

resource "azurerm_resource_group" "lab04" {
  name     = "az104-rg4"
  location = "germanywestcentral"
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "core_services" {
  name                = "CoreServicesVnet"
  location            = azurerm_resource_group.lab04.location
  resource_group_name = azurerm_resource_group.lab04.name
  address_space       = ["10.20.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "shared_services" {
  name                 = "SharedServicesSubnet"
  resource_group_name  = azurerm_resource_group.lab04.name
  virtual_network_name = azurerm_virtual_network.core_services.name
  address_prefixes     = ["10.20.10.0/24"]
}

resource "azurerm_subnet" "database" {
  name                 = "DatabaseSubnet"
  virtual_network_name = azurerm_virtual_network.core_services.name
  resource_group_name  = azurerm_resource_group.lab04.name
  address_prefixes     = ["10.20.20.0/24"]
}

resource "azurerm_virtual_network" "manufacturing" {
  name                = "ManufacturingVnet"
  location            = azurerm_resource_group.lab04.location
  resource_group_name = azurerm_resource_group.lab04.name
  address_space       = ["10.30.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "sensor1" {
  name                 = "SensorSubnet1"
  resource_group_name  = azurerm_resource_group.lab04.name
  virtual_network_name = azurerm_virtual_network.manufacturing.name
  address_prefixes     = ["10.30.20.0/24"]
}

resource "azurerm_subnet" "sensor2" {
  name                 = "SensorSubnet2"
  virtual_network_name = azurerm_virtual_network.manufacturing.name
  resource_group_name  = azurerm_resource_group.lab04.name
  address_prefixes     = ["10.30.21.0/24"]
}

resource "azurerm_application_security_group" "web" {
  name                = "asg-web"
  location            = azurerm_resource_group.lab04.location
  resource_group_name = azurerm_resource_group.lab04.name
  tags                = local.common_tags
}

resource "azurerm_network_security_group" "secure" {
  name                = "myNSGSecure"
  location            = azurerm_resource_group.lab04.location
  resource_group_name = azurerm_resource_group.lab04.name
  tags                = local.common_tags
}

resource "azurerm_network_security_rule" "allow_asg" {
  name                                  = "AllowASG"
  priority                              = 100
  direction                             = "Inbound"
  access                                = "Allow"
  protocol                              = "Tcp"
  source_port_range                     = "*"
  destination_port_ranges               = ["80", "443"]
  source_application_security_group_ids = [azurerm_application_security_group.web.id]
  destination_address_prefix            = "*"
  resource_group_name                   = azurerm_resource_group.lab04.name
  network_security_group_name           = azurerm_network_security_group.secure.name
}

resource "azurerm_network_security_rule" "deny_internet" {
  name                        = "DenyInternetOutbound"
  priority                    = 4096
  direction                   = "Outbound"
  access                      = "Deny"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = "*"
  destination_address_prefix  = "Internet"
  resource_group_name         = azurerm_resource_group.lab04.name
  network_security_group_name = azurerm_network_security_group.secure.name
}

resource "azurerm_subnet_network_security_group_association" "shared_services_nsg" {
  subnet_id                 = azurerm_subnet.shared_services.id
  network_security_group_id = azurerm_network_security_group.secure.id
}

# --- Змінено ім'я домену на yurii ---
resource "azurerm_dns_zone" "public" {
  name                = "yurii-contoso.com"
  resource_group_name = azurerm_resource_group.lab04.name
  tags                = local.common_tags
}

resource "azurerm_dns_a_record" "www" {
  name                = "www"
  zone_name           = azurerm_dns_zone.public.name
  resource_group_name = azurerm_resource_group.lab04.name
  ttl                 = 3600
  records             = ["10.1.1.4"]
}

# --- Змінено ім'я домену на yurii ---
resource "azurerm_private_dns_zone" "private" {
  name                = "private.yurii-contoso.com"
  resource_group_name = azurerm_resource_group.lab04.name
  tags                = local.common_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "manufacturing_link" {
  name                  = "manufacturing-link"
  resource_group_name   = azurerm_resource_group.lab04.name
  private_dns_zone_name = azurerm_private_dns_zone.private.name
  virtual_network_id    = azurerm_virtual_network.manufacturing.id
  registration_enabled  = false
  tags                  = local.common_tags
}

resource "azurerm_private_dns_a_record" "sensorvm" {
  name                = "sensorvm"
  zone_name           = azurerm_private_dns_zone.private.name
  resource_group_name = azurerm_resource_group.lab04.name
  ttl                 = 3600
  records             = ["10.1.1.4"]
}

output "core_vnet" {
  description = "Name of the Core Services VNet"
  value       = azurerm_virtual_network.core_services.name
}

output "manufacturing_vnet" {
  description = "Name of the Manufacturing VNet"
  value       = azurerm_virtual_network.manufacturing.name
}

output "asg_name" {
  description = "Application Security Group identifier"
  value       = azurerm_application_security_group.web.name
}

output "nsg_name" {
  description = "Network Security Group identifier"
  value       = azurerm_network_security_group.secure.name
}

output "public_dns_zone" {
  description = "Public facing DNS zone"
  value       = azurerm_dns_zone.public.name
}

output "private_dns_zone" {
  description = "Internal DNS zone"
  value       = azurerm_private_dns_zone.private.name
}

