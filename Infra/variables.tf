# variable "resource_group_name" {
#   type        = string
#   description = "Resource Group name"
# }

variable "location" {
  type    = string
  default = "East Asia"
}
variable "app_service_plan_name" {
  type = string
}

variable "backend_app_name" {
  type = string
}

variable "frontend_app_name" {
  type = string
}
