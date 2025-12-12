data "azurerm_role_definition" "vm_contrib_builtin" {
  name = "Virtual Machine Contributor"
}

data "azuread_group" "helpdesk_group" {
  display_name = "helpdesk"
}

resource "azurerm_management_group" "lab_mgmt_group" {
  name         = "az104-mg1"
  display_name = "az104-mg1"
}

locals {
  target_scope = azurerm_management_group.lab_mgmt_group.id
}

resource "azurerm_role_definition" "support_role_def" {
  name        = "Custom Support Request"
  scope       = local.target_scope
  description = "Custom contributor role for support requests."

  permissions {
    actions     = ["Microsoft.Support/*"]
    not_actions = ["Microsoft.Support/register/action"]
  }

  assignable_scopes = [
    local.target_scope
  ]
}

resource "azurerm_role_assignment" "assign_vm_role" {
  scope              = local.target_scope
  role_definition_id = data.azurerm_role_definition.vm_contrib_builtin.id
  principal_id       = data.azuread_group.helpdesk_group.object_id
}

resource "azurerm_role_assignment" "assign_support_role" {
  scope              = local.target_scope
  role_definition_id = azurerm_role_definition.support_role_def.role_definition_resource_id
  principal_id       = data.azuread_group.helpdesk_group.object_id
}
