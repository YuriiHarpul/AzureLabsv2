terraform {
  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.6.0"
    }
  }
}

provider "azuread" {}

data "azuread_client_config" "current_admin" {}

locals {
  tenant_domain = "yuriiharpulgmail.onmicrosoft.com"
  guest_email   = "yurii.garpul@gmail.com" 
}

resource "azuread_user" "az104_user1" {
  user_principal_name = "az104-user1@${local.tenant_domain}"
  display_name        = "az104-user1"
  mail_nickname       = "az104-user1"
  password            = "InitialP@ssw0rd123!"
  force_password_change = false 
  account_enabled       = true

  job_title           = "IT Lab Administrator"
  department          = "IT"
  usage_location      = "US"
}

resource "azuread_invitation" "external_guest" {
  user_display_name  = "External Guest User"
  user_email_address = local.guest_email
  redirect_url       = "https://portal.azure.com"
}

resource "azuread_group" "it_lab_administrators" {
  display_name     = "IT Lab Administrators"
  description      = "Administrators that manage the IT lab"
  security_enabled = true
  
  owners = [data.azuread_client_config.current_admin.object_id]
}

resource "azuread_group_member" "member_internal" {
  group_object_id  = azuread_group.it_lab_administrators.object_id
  member_object_id = azuread_user.az104_user1.object_id
}

resource "azuread_group_member" "member_external" {
  group_object_id  = azuread_group.it_lab_administrators.object_id
  member_object_id = azuread_invitation.external_guest.user_id
}

output "internal_user_upn" {
  value       = azuread_user.az104_user1.user_principal_name
}

output "guest_invitation_id" {
  value       = azuread_invitation.external_guest.user_id
}

output "group_name" {
  value       = azuread_group.it_lab_administrators.display_name
}
