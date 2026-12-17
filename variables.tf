variable "storage_account_name" {
  description = "The name of the storage account for the lab resources"
  type        = string
  default     = "aitfsecuritylab317794"
}

variable "resource_group_name" {
  description = "The name of the resource group for the lab resources"
  type        = string
  default     = "azure-ai-terraform-security"
}

variable "location" {
  description = "The location for the Terraform backend resources"
  type        = string
  default     = "eastus"
}

variable "openai_account_name" {
  description = "Globally unique Azure OpenAI account name"
  type        = string
  default     = "azure-ai-terraform-security-openai"
}

variable "openai_deployment_name" {
  description = "Name used by applications when calling the model"
  type        = string
  default     = "lab-chat"
}

variable "openai_model_name" {
  description = "Azure OpenAI model name"
  type        = string
  default     = "gpt-5.1"
}

variable "openai_model_version" {
  description = "Available model version"
  type        = string
  default     = "2025-11-13"
}