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
  region       = "switzerlandnorth"
  rg_name      = "az104-rg5"
  admin_user   = "localadmin"
  
  common_tags = {
    Environment = "Lab05"
    ManagedBy   = "Terraform"
  }
}

resource "azurerm_resource_group" "main" {
  name     = local.rg_name
  location = local.region
  tags     = local.common_tags
}

resource "random_password" "vm_pwd" {
  length           = 16
  special          = true
  override_special = "!@#$%"
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
}


resource "azurerm_virtual_network" "vnet_core" {
  name                = "CoreServicesVnet"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "subnet_core" {
  name                 = "Core"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet_core.name
  address_prefixes     = ["10.0.0.0/24"]
}

resource "azurerm_network_interface" "nic_core" {
  name                = "core-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet_core.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "vm_core" {
  name                = "CoreServicesVM"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = "Standard_D2s_v3"
  admin_username      = local.admin_user
  admin_password      = random_password.vm_pwd.result
  
  network_interface_ids = [
    azurerm_network_interface.nic_core.id,
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2019-Datacenter"
    version   = "latest"
  }
  tags = local.common_tags
}

resource "azurerm_virtual_network" "vnet_mfg" {
  name                = "ManufacturingVnet"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["172.16.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "subnet_mfg" {
  name                 = "Manufacturing"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet_mfg.name
  address_prefixes     = ["172.16.0.0/24"]
}

resource "azurerm_network_interface" "nic_mfg" {
  name                = "manufacturing-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet_mfg.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "vm_mfg" {
  name                = "ManufacturingVM"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = "Standard_D2s_v3"
  admin_username      = local.admin_user
  admin_password      = random_password.vm_pwd.result
  
  network_interface_ids = [
    azurerm_network_interface.nic_mfg.id,
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2019-Datacenter"
    version   = "latest"
  }
  tags = local.common_tags
}

resource "azurerm_virtual_network_peering" "peer_core_to_mfg" {
  name                      = "Core-to-Manufacturing"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_core.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_mfg.id
  
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
}

resource "azurerm_virtual_network_peering" "peer_mfg_to_core" {
  name                      = "Manufacturing-to-Core"
  resource_group_name       = azurerm_resource_group.main.name
  virtual_network_name      = azurerm_virtual_network.vnet_mfg.name
  remote_virtual_network_id = azurerm_virtual_network.vnet_core.id

  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
}


resource "azurerm_subnet" "subnet_perimeter" {
  name                 = "perimeter"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet_core.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_route_table" "rt_core" {
  name                          = "rt-CoreServices"
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  bgp_route_propagation_enabled = false
  tags                          = local.common_tags
}

resource "azurerm_route" "route_perimeter_to_core" {
  name                   = "PerimetertoCore"
  resource_group_name    = azurerm_resource_group.main.name
  route_table_name       = azurerm_route_table.rt_core.name
  address_prefix         = "10.0.0.0/16" 
  next_hop_type          = "VirtualAppliance" 
  next_hop_in_ip_address = "10.0.1.7" 
}

resource "azurerm_subnet_route_table_association" "assoc_core_rt" {
  subnet_id      = azurerm_subnet.subnet_core.id
  route_table_id = azurerm_route_table.rt_core.id
}

output "generated_vm_password" {
  value     = random_password.vm_pwd.result
  sensitive = true
}
