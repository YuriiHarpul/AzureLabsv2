terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    azapi = {
      source  = "azure/azapi"
      version = "~> 1.13"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "b7bc9d75-d4cb-4776-9f79-10ffd01b6d26"
}

provider "azapi" {}

locals {
  target_location = "eastus"
  tag_name        = "CostCenter"
  tag_val         = "000"
}

resource "azurerm_resource_group" "main_rg" {
  name     = "az104-rg2"
  location = local.target_location

  tags = {
    (local.tag_name) = local.tag_val
  }
}

data "azurerm_policy_definition" "def_require_tag" {
  display_name = "Require a tag and its value on resources"
}

data "azurerm_policy_definition" "def_inherit_tag" {
  display_name = "Inherit a tag from the resource group if missing"
}

resource "azapi_resource" "policy_assign_require" {
  type      = "Microsoft.Authorization/policyAssignments@2021-06-01"
  name      = "Require-CostCenter-Tag"
  location  = local.target_location
  parent_id = azurerm_resource_group.main_rg.id

  body = jsonencode({
    properties = {
      displayName     = "Require Cost Center tag and its value on resources"
      description     = "Enforces the presence of the Cost Center tag on all resources."
      enforcementMode = "Default"
      policyDefinitionId = data.azurerm_policy_definition.def_require_tag.id
      parameters = {
        tagName = {
          value = local.tag_name
        }
        tagValue = {
          value = local.tag_val
        }
      }
    }
  })
}

resource "azapi_resource" "policy_assign_inherit" {
  type      = "Microsoft.Authorization/policyAssignments@2021-06-01"
  name      = "Inherit-CostCenter-Tag"
  location  = local.target_location
  parent_id = azurerm_resource_group.main_rg.id

  body = jsonencode({
    identity = {
      type = "SystemAssigned"
    }
    properties = {
      displayName     = "Inherit Cost Center tag if missing"
      description     = "Automatically applies the Cost Center tag from the RG if not present."
      enforcementMode = "Default"
      policyDefinitionId = data.azurerm_policy_definition.def_inherit_tag.id
      parameters = {
        tagName = {
          value = local.tag_name
        }
      }
    }
  })
}

resource "azurerm_management_lock" "rg_safety_lock" {
  name       = "rg-lock"
  scope      = azurerm_resource_group.main_rg.id
  lock_level = "CanNotDelete"
  notes      = "Prevent accidental deletion of the lab resource group."
}

output "rg_info" {
  value = azurerm_resource_group.main_rg.name
}

output "applied_policy_names" {
  value = [
    azapi_resource.policy_assign_require.name,
    azapi_resource.policy_assign_inherit.name
  ]
}

output "lock_status" {
  value = azurerm_management_lock.rg_safety_lock.name
}
