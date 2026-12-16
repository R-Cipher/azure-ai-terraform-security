variable "storage_account_name" {
  description = "The name of the storage account for the Terraform backend"
  type        = string
  default     = "aitfsecuritylab317794"
}

variable "resource_group_name" {
  description = "The name of the resource group for the Terraform backend"
  type        = string
  default     = "azure-ai-terraform-security"
}

variable "location" {
  description = "The location for the Terraform backend resources"
  type        = string
  default     = "eastus"
}