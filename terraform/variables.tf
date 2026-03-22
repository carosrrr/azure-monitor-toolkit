variable "project_name" {
  description = "Project name"
  type        = string
  default     = "monitor"
}

variable "environment" {
  description = "Environment: dev or prod"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus"
}

variable "alert_email" {
  description = "Email for alert notifications"
  type        = string
}

variable "alert_sms_phone" {
  description = "Phone number for SMS alerts (digits only, no +)"
  type        = string
  default     = ""
}

variable "alert_sms_country_code" {
  description = "Country code for SMS (e.g., 55 for Brazil)"
  type        = string
  default     = "55"
}

variable "log_retention_days" {
  description = "Log retention in days"
  type        = number
  default     = 30
}

variable "monthly_budget" {
  description = "Monthly budget in USD for cost alerts"
  type        = number
  default     = 100
}
