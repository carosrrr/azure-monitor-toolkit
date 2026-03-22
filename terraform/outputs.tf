output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  value = azurerm_log_analytics_workspace.main.name
}

output "critical_action_group_id" {
  value = azurerm_monitor_action_group.critical.id
}

output "warning_action_group_id" {
  value = azurerm_monitor_action_group.warning.id
}

output "resource_group_name" {
  value = azurerm_resource_group.monitoring.name
}
