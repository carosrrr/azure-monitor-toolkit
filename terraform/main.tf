# ============================================================
# Azure Monitor Infrastructure as Code
# ============================================================
# Deploys: Log Analytics, Action Groups, Alert Rules,
# and Diagnostic Settings for a complete monitoring stack.
# ============================================================

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.80"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "Terraform"
  }
}

# --- Resource Group ---
resource "azurerm_resource_group" "monitoring" {
  name     = "rg-monitoring-${local.name_prefix}"
  location = var.location
  tags     = local.common_tags
}

# --- Log Analytics Workspace ---
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# --- Action Group: Critical (email + SMS) ---
resource "azurerm_monitor_action_group" "critical" {
  name                = "ag-critical-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.monitoring.name
  short_name          = "critical"
  tags                = local.common_tags

  email_receiver {
    name          = "email-primary"
    email_address = var.alert_email
  }

  dynamic "sms_receiver" {
    for_each = var.alert_sms_phone != "" ? [1] : []
    content {
      name         = "sms-oncall"
      country_code = var.alert_sms_country_code
      phone_number = var.alert_sms_phone
    }
  }
}

# --- Action Group: Warning (email only) ---
resource "azurerm_monitor_action_group" "warning" {
  name                = "ag-warning-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.monitoring.name
  short_name          = "warning"
  tags                = local.common_tags

  email_receiver {
    name          = "email-primary"
    email_address = var.alert_email
  }
}

# --- Service Health Alert ---
resource "azurerm_monitor_activity_log_alert" "service_health" {
  name                = "alert-service-health-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.monitoring.name
  scopes              = ["/subscriptions/${data.azurerm_subscription.current.subscription_id}"]
  description         = "Alert on Azure service health incidents affecting our region"
  tags                = local.common_tags

  criteria {
    category = "ServiceHealth"

    service_health {
      locations = [var.location]
      events    = ["Incident", "Maintenance"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.critical.id
  }
}

# --- Resource Health Alert ---
resource "azurerm_monitor_activity_log_alert" "resource_health" {
  name                = "alert-resource-health-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.monitoring.name
  scopes              = ["/subscriptions/${data.azurerm_subscription.current.subscription_id}"]
  description         = "Alert when any resource becomes unhealthy"
  tags                = local.common_tags

  criteria {
    category = "ResourceHealth"

    resource_health {
      current  = ["Degraded", "Unavailable"]
      previous = ["Available"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.critical.id
  }
}

# --- Budget Alert ---
resource "azurerm_consumption_budget_subscription" "monthly" {
  name            = "budget-${local.name_prefix}"
  subscription_id = data.azurerm_subscription.current.id
  amount          = var.monthly_budget
  time_grain      = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"

    contact_emails = [var.alert_email]
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"

    contact_emails = [var.alert_email]
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}

data "azurerm_subscription" "current" {}
