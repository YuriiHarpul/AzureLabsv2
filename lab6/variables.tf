variable "resource_group_name" {
  type    = string
  default = "az104-rg6-v4"
}

variable "location" {
  type    = string
   default = "France Central"
}

variable "vnet_name" {
  type    = string
  default = "az104-06-vnet-v4"
}

variable "vnet_address_space" {
  type    = list(string)
  default = ["10.60.0.0/16"]
}

variable "subnets" {
  type    = map(string)
  default = {
    subnet0 = "10.60.0.0/24"
    subnet1 = "10.60.1.0/24"
    subnet2 = "10.60.2.0/24"
  }
}

variable "nsg_name" {
  type    = string
  default = "az104-06-nsg-v4"
}

variable "vm_size" {
  type    = string
  default = "Standard_B1s"
}

variable "admin_username" {
  type    = string
  default = "localadmin"
}

variable "admin_password" {
  type      = string
  sensitive = true
  default   = "P@ssw0rd1234!"
}
