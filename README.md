# Azure Monitor & Alerting Toolkit

PowerShell and Terraform toolkit for configuring Azure Monitor alerts, diagnostic settings, and dashboards. Automates the setup of a complete monitoring stack for Azure infrastructure.

## What It Does

```
+---------------------------------------------------------------+
|                   Azure Monitor Toolkit                        |
+-------------------+---------------------+---------------------+
|  Alert Rules      |  Diagnostic Logs    |  Dashboard          |
+-------------------+---------------------+---------------------+
|  VM CPU > 80%     |  Key Vault audits   |  VM Performance     |
|  VM Disk > 90%    |  NSG flow logs      |  Storage Metrics    |
|  VM Unresponsive  |  Storage access     |  Alert Summary      |
|  Storage errors   |  Activity log       |  Resource Health    |
|  SQL DTU > 85%    |  SQL diagnostics    |  Cost Trend         |
|  Budget exceeded  |                     |                     |
+-------------------+---------------------+---------------------+
                        |
                        v
              +-------------------+
              |  Action Groups    |
              +-------------------+
              |  Email team       |
              |  SMS on-call      |
              |  Webhook (Slack)  |
              |  Azure Function   |
              +-------------------+
```

## Project Structure

```
azure-monitor-toolkit/
|
+-- scripts/
|   +-- Set-AlertRules.ps1              # Create metric alert rules
|   +-- Set-DiagnosticSettings.ps1      # Enable diagnostic logs
|   +-- Set-ActionGroups.ps1            # Configure notification channels
|   +-- Get-AlertSummary.ps1            # Report fired alerts
|
+-- terraform/
|   +-- main.tf                         # Full monitoring stack as IaC
|   +-- variables.tf
|   +-- outputs.tf
|   +-- providers.tf
|
+-- config/
|   +-- alert-rules.json               # Alert rule definitions
|   +-- diagnostic-targets.json         # Resources to enable logging
|
+-- docs/
|   +-- alert-reference.md             # All alert types explained
|
+-- .gitignore
+-- LICENSE
+-- README.md
```

## Two Approaches

### 1. PowerShell Scripts (imperative)
Good for quick setup, one-off configurations, and environments where Terraform is not used. Run scripts directly against your Azure subscription.

### 2. Terraform (declarative)
Good for repeatable, version-controlled infrastructure. Deploy the entire monitoring stack as code. Integrates with the CI/CD pipeline from the `azure-cicd-pipeline` project.

## Quick Start (PowerShell)

```powershell
# Install Azure module
Install-Module Az -Scope CurrentUser

# Login
Connect-AzAccount

# Configure action groups (who gets notified)
.\scripts\Set-ActionGroups.ps1 -ResourceGroupName "rg-monitoring" `
    -EmailAddress "team@company.com"

# Enable diagnostic logs on all supported resources
.\scripts\Set-DiagnosticSettings.ps1 -ResourceGroupName "rg-myproject-prod" `
    -WorkspaceId "/subscriptions/.../resourceGroups/.../providers/.../workspaces/log-prod"

# Create alert rules
.\scripts\Set-AlertRules.ps1 -ResourceGroupName "rg-myproject-prod" `
    -ActionGroupId "/subscriptions/.../resourceGroups/.../providers/.../actionGroups/ag-prod"

# View alert summary
.\scripts\Get-AlertSummary.ps1 -ResourceGroupName "rg-myproject-prod" -Days 7
```

## Quick Start (Terraform)

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit with your values
terraform init
terraform apply
```

## Alert Rules Included

### VM Alerts
| Alert | Condition | Severity |
|-------|-----------|----------|
| High CPU | CPU > 80% for 5 min | Warning |
| Critical CPU | CPU > 95% for 5 min | Critical |
| High Memory | Memory > 85% for 5 min | Warning |
| Disk Full | Disk usage > 90% | Critical |
| VM Unresponsive | Heartbeat missing 5 min | Critical |

### Storage Alerts
| Alert | Condition | Severity |
|-------|-----------|----------|
| High Latency | E2E latency > 1000ms | Warning |
| Availability Drop | Availability < 99.9% | Critical |
| Capacity Warning | Used capacity > 80% | Warning |

### General Alerts
| Alert | Condition | Severity |
|-------|-----------|----------|
| Resource Health | Degraded or Unavailable | Critical |
| Budget Exceeded | Cost > threshold | Warning |
| Service Health | Azure service issues in your region | Critical |

## Diagnostic Logging

The toolkit enables diagnostic logging for:
- Virtual Machines (performance counters, syslog)
- Network Security Groups (flow logs)
- Key Vaults (audit events)
- Storage Accounts (read/write/delete operations)
- SQL Databases (query stats, errors)
- Activity Log (subscription-level operations)

All logs are sent to a central Log Analytics Workspace for unified querying.

## Action Group Types

| Channel | Use Case |
|---------|----------|
| Email | Primary notification for all alerts |
| SMS | Critical-only, on-call phone |
| Webhook | Slack/Teams integration |
| Azure Function | Custom automation (e.g., auto-scale, restart) |

## License

MIT License - see [LICENSE](LICENSE) for details.

## Author

**Caio Santana** - IT Infrastructure & Cloud Engineer
- [LinkedIn](https://www.linkedin.com/in/caiosantana/)
- [GitHub](https://github.com/carosrrr)
- [Portfolio](https://carosrrr.github.io)
