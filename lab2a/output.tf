output "mgmt_group_id" {
  value = azurerm_management_group.lab_mgmt_group.id
}

output "custom_role_name" {
  value = azurerm_role_definition.support_role_def.name
}
