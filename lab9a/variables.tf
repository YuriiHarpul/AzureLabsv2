variable "resource_group_name" {
  type    = string
  default = "az104-rg9-v4"
}

variable "location" {
  type    = string
  default = "switzerlandnorth"
}

variable "app_service_plan_name" {
  type    = string
  default = "az104-asp-09"
}

variable "repo_url" {
  type    = string
  default = "https://github.com/Azure-Samples/php-docs-hello-world"
}

variable "repo_branch" {
  type    = string
  default = "master"
}
