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
    Environment = "Lab06"
    Project     = "TrafficManagement"
  }

  vm_setup = {
    vm0 = {
      name = "az104-06-vm0"
      cidr = "10.60.0.0/24"
      script = <<-EOT
        Install-WindowsFeature -name Web-Server -IncludeManagementTools;
        Remove-Item C:\inetpub\wwwroot\iisstart.htm;
        Add-Content -Path C:\inetpub\wwwroot\iisstart.htm -Value $('Hello World from ' + $env:computername);
      EOT
    }
    vm1 = {
      name = "az104-06-vm1"
      cidr = "10.60.1.0/24"
      script = <<-EOT
        Install-WindowsFeature -name Web-Server -IncludeManagementTools;
        Remove-Item C:\inetpub\wwwroot\iisstart.htm;
        Add-Content -Path C:\inetpub\wwwroot\iisstart.htm -Value $('Hello World from ' + $env:computername);
        New-Item -Path C:\inetpub\wwwroot\image -ItemType Directory;
        New-Item -Path C:\inetpub\wwwroot\image\iisstart.htm -ItemType File;
        Add-Content -Path C:\inetpub\wwwroot\image\iisstart.htm -Value $('Image from ' + $env:computername);
      EOT
    }
    vm2 = {
      name = "az104-06-vm2"
      cidr = "10.60.2.0/24"
      script = <<-EOT
        Install-WindowsFeature -name Web-Server -IncludeManagementTools;
        Remove-Item C:\inetpub\wwwroot\iisstart.htm;
        Add-Content -Path C:\inetpub\wwwroot\iisstart.htm -Value $('Hello World from ' + $env:computername);
        New-Item -Path C:\inetpub\wwwroot\video -ItemType Directory;
        New-Item -Path C:\inetpub\wwwroot\video\iisstart.htm -ItemType File;
        Add-Content -Path C:\inetpub\wwwroot\video\iisstart.htm -Value $('Video from ' + $env:computername);
      EOT
    }
  }
}

resource "azurerm_resource_group" "lab" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "vnet" {
  name                = var.vnet_name
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  address_space       = var.vnet_address_space
  tags                = local.tags
}

resource "azurerm_subnet" "subnets" {
  for_each             = local.vm_setup
  name                 = "subnet-${each.key}"
  resource_group_name  = azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [each.value.cidr]
}

resource "azurerm_subnet" "appgw" {
  name                 = "subnet-appgw"
  resource_group_name  = azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.60.3.224/27"]
}

resource "azurerm_network_security_group" "nsg" {
  name                = var.nsg_name
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  tags                = local.tags

  security_rule {
    name                       = "AllowHTTP"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_public_ip" "lb_pip" {
  name                = "az104-lbpip"
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_public_ip" "agw_pip" {
  name                = "az104-gwpip"
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "nics" {
  for_each            = local.vm_setup
  name                = "nic-${each.value.name}"
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  tags                = local.tags

  ip_configuration {
    name                          = "ip-config"
    subnet_id                     = azurerm_subnet.subnets[each.key].id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_network_interface_security_group_association" "nsg_assoc" {
  for_each                  = local.vm_setup
  network_interface_id      = azurerm_network_interface.nics[each.key].id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

resource "azurerm_windows_virtual_machine" "vms" {
  for_each              = local.vm_setup
  name                  = each.value.name
  resource_group_name   = azurerm_resource_group.lab.name
  location              = azurerm_resource_group.lab.location
  size                  = var.vm_size
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.nics[each.key].id]
  tags                  = local.tags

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
}

resource "azurerm_virtual_machine_extension" "scripts" {
  for_each             = local.vm_setup
  name                 = "iis-install-${each.key}"
  virtual_machine_id   = azurerm_windows_virtual_machine.vms[each.key].id
  publisher            = "Microsoft.Compute"
  type                 = "CustomScriptExtension"
  type_handler_version = "1.10"

  settings = jsonencode({
    commandToExecute = "powershell.exe -ExecutionPolicy Unrestricted -Command \"${each.value.script}\""
  })
}

resource "azurerm_lb" "loadbalancer" {
  name                = "az104-lb"
  location            = azurerm_resource_group.lab.location
  resource_group_name = azurerm_resource_group.lab.name
  sku                 = "Standard"
  tags                = local.tags

  frontend_ip_configuration {
    name                 = "az104-fe"
    public_ip_address_id = azurerm_public_ip.lb_pip.id
  }
}

resource "azurerm_lb_backend_address_pool" "lb_pool" {
  loadbalancer_id = azurerm_lb.loadbalancer.id
  name            = "az104-be"
}

resource "azurerm_lb_probe" "probe" {
  loadbalancer_id = azurerm_lb.loadbalancer.id
  name            = "az104-hp"
  port            = 80
  protocol        = "Tcp"
}

resource "azurerm_lb_rule" "rule" {
  loadbalancer_id                = azurerm_lb.loadbalancer.id
  name                           = "az104-lbrule"
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "az104-fe"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.lb_pool.id]
  probe_id                       = azurerm_lb_probe.probe.id
}

resource "azurerm_network_interface_backend_address_pool_association" "lb_assoc_vm0" {
  network_interface_id    = azurerm_network_interface.nics["vm0"].id
  ip_configuration_name   = "ip-config"
  backend_address_pool_id = azurerm_lb_backend_address_pool.lb_pool.id
}

resource "azurerm_network_interface_backend_address_pool_association" "lb_assoc_vm1" {
  network_interface_id    = azurerm_network_interface.nics["vm1"].id
  ip_configuration_name   = "ip-config"
  backend_address_pool_id = azurerm_lb_backend_address_pool.lb_pool.id
}

resource "azurerm_application_gateway" "agw" {
  name                = "az104-appgw"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  tags                = local.tags

  sku {
    name     = "Standard_v2"
    tier     = "Standard_v2"
    capacity = 2
  }

  gateway_ip_configuration {
    name      = "appgw-ip-config"
    subnet_id = azurerm_subnet.appgw.id
  }

  frontend_port {
    name = "port_80"
    port = 80
  }

  frontend_ip_configuration {
    name                 = "appgw-frontend"
    public_ip_address_id = azurerm_public_ip.agw_pip.id
  }

  backend_address_pool {
    name = "az104-imagebe"
  }

  backend_address_pool {
    name = "az104-videobe"
  }

  backend_http_settings {
    name                  = "http-settings"
    cookie_based_affinity = "Disabled"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 20
  }

  http_listener {
    name                           = "listener"
    frontend_ip_configuration_name = "appgw-frontend"
    frontend_port_name             = "port_80"
    protocol                       = "Http"
  }

  url_path_map {
    name                               = "url-map"
    default_backend_address_pool_name  = "az104-imagebe"
    default_backend_http_settings_name = "http-settings"

    path_rule {
      name                       = "images"
      paths                      = ["/image/*"]
      backend_address_pool_name  = "az104-imagebe"
      backend_http_settings_name = "http-settings"
    }

    path_rule {
      name                       = "videos"
      paths                      = ["/video/*"]
      backend_address_pool_name  = "az104-videobe"
      backend_http_settings_name = "http-settings"
    }
  }

  request_routing_rule {
    name               = "rule-1"
    rule_type          = "PathBasedRouting"
    http_listener_name = "listener"
    url_path_map_name  = "url-map"
    priority           = 10
  }
  
  # ВИПРАВЛЕНО: Використовуємо старішу, але підтримувану політику, щоб уникнути помилок
  ssl_policy {
    policy_name = "AppGwSslPolicy20170401S" 
    policy_type = "Predefined"
  }
}

resource "azurerm_network_interface_application_gateway_backend_address_pool_association" "agw_assoc_vm1" {
  network_interface_id    = azurerm_network_interface.nics["vm1"].id
  ip_configuration_name   = "ip-config"
  backend_address_pool_id = tolist(azurerm_application_gateway.agw.backend_address_pool)[0].id
}

resource "azurerm_network_interface_application_gateway_backend_address_pool_association" "agw_assoc_vm2" {
  network_interface_id    = azurerm_network_interface.nics["vm2"].id
  ip_configuration_name   = "ip-config"
  backend_address_pool_id = tolist(azurerm_application_gateway.agw.backend_address_pool)[1].id
}

output "lb_public_ip" {
  value = azurerm_public_ip.lb_pip.ip_address
}

output "agw_public_ip" {
  value = azurerm_public_ip.agw_pip.ip_address
}
