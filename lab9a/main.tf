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
    Environment = "Lab09"
    Project     = "WebApps"
  }
}

resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_service_plan" "plan" {
  name                = var.app_service_plan_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "S1"
  tags                = local.tags
}

resource "azurerm_linux_web_app" "web" {
  name                = "az104-app-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_service_plan.plan.location
  service_plan_id     = azurerm_service_plan.plan.id
  tags                = local.tags

  site_config {
    application_stack {
      php_version = "8.2"
    }
    always_on = true
  }
}

resource "azurerm_linux_web_app_slot" "slot" {
  name           = "staging"
  app_service_id = azurerm_linux_web_app.web.id

  site_config {
    application_stack {
      php_version = "8.2"
    }
    always_on = true
  }

  tags = local.tags
}

resource "azurerm_app_service_source_control_slot" "git_deploy" {
  slot_id                = azurerm_linux_web_app_slot.slot.id
  repo_url               = var.repo_url
  branch                 = var.repo_branch
  use_manual_integration = true
}

resource "azurerm_monitor_autoscale_setting" "scaling" {
  name                = "autoscale-cpu"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  target_resource_id  = azurerm_service_plan.plan.id

  profile {
    name = "AutoScalingProfile"

    capacity {
      default = 1
      minimum = 1
      maximum = 2
    }

    rule {
      metric_trigger {
        metric_name        = "CpuPercentage"
        metric_resource_id = azurerm_service_plan.plan.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = 70
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }

    rule {
      metric_trigger {
        metric_name        = "CpuPercentage"
        metric_resource_id = azurerm_service_plan.plan.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = 30
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }
}

output "prod_url" {
  value = "https://${azurerm_linux_web_app.web.default_hostname}"
}

output "staging_url" {
  value = "https://${azurerm_linux_web_app_slot.slot.default_hostname}"
}
