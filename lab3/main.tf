terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "b7bc9d75-d4cb-4776-9f79-10ffd01b6d26"
}

locals {
  location = "germanywestcentral"
  rg_name  = "az104-rg3"
  
  disks_map = {
    "disk1" = { name = "az104-disk1", type = "Standard_LRS",    size = 32, tag = "TerraformDemo" }
    "disk2" = { name = "az104-disk2", type = "Standard_LRS",    size = 32, tag = "EditedTemplate" }
    "disk3" = { name = "az104-disk3", type = "StandardSSD_LRS", size = 32, tag = "PowerShellDeploy" }
    "disk4" = { name = "az104-disk4", type = "StandardSSD_LRS", size = 32, tag = "CLIDeploy" }
    "disk5" = { name = "az104-disk5", type = "Premium_LRS",     size = 32, tag = "BicepDeploy" }
  }
}

resource "azurerm_resource_group" "lab_rg" {
  name     = local.rg_name
  location = local.location

  tags = {
    Environment = "Lab03"
    Owner       = "Student"
  }
}

resource "azurerm_managed_disk" "lab_disks" {
  for_each = local.disks_map

  name                 = each.value.name
  location             = azurerm_resource_group.lab_rg.location
  resource_group_name  = azurerm_resource_group.lab_rg.name
  storage_account_type = each.value.type
  disk_size_gb         = each.value.size
  create_option        = "Empty"

  tags = {
    Purpose = each.value.tag
  }
}

output "rg_info" {
  value = azurerm_resource_group.lab_rg.name
}

output "location_info" {
  value = azurerm_resource_group.lab_rg.location
}

output "disk_names" {
  value = [for d in azurerm_managed_disk.lab_disks : d.name]
}
