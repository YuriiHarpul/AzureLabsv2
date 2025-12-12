variable "resource_group_name" {
  type    = string
  default = "az104-rg9b"
}

variable "location" {
  type    = string
  default = "switzerlandnorth"
}

variable "container_group_name" {
  type    = string
  default = "az104-c1"
}

variable "image_name" {
  type    = string
  default = "mcr.microsoft.com/azuredocs/aci-helloworld:latest"
}
