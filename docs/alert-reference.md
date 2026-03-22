# Alert Reference Guide

Quick reference for all alert types in this toolkit and how to respond to them.

## Severity Levels

| Severity | Label | Response Time | Action |
|----------|-------|---------------|--------|
| Sev 0 | Critical | Immediate | Page on-call, investigate now |
| Sev 1 | Error | < 1 hour | Investigate within the hour |
| Sev 2 | Warning | < 4 hours | Investigate during business hours |
| Sev 3 | Informational | Next business day | Review in daily standup |

## VM Alerts

### High CPU (Sev 2)
**Condition:** Average CPU > 80% for 5 minutes
**Possible causes:** Application load spike, runaway process, insufficient VM size
**Response:**
1. Check which process is consuming CPU: `top` (Linux) or Task Manager (Windows)
2. If it is application load, consider scaling up the VM or adding auto-scale
3. If it is a runaway process, restart the service
4. If it is persistent, resize the VM to a larger SKU

### Critical CPU (Sev 1)
**Condition:** Average CPU > 95% for 5 minutes
**Response:** Same as High CPU but treat as urgent. The VM may become unresponsive.

### VM Unresponsive (Sev 0)
**Condition:** No heartbeat for 5 minutes
**Response:**
1. Check VM status in Azure Portal
2. Try restarting the VM from the portal
3. Check boot diagnostics for errors
4. If VM won't start, check for Azure service health issues

## Storage Alerts

### High Latency (Sev 2)
**Condition:** End-to-end latency > 1000ms
**Possible causes:** Network congestion, storage throttling, large file operations
**Response:**
1. Check storage metrics for throttling (HTTP 503 responses)
2. Review if there is a bulk operation running
3. Consider upgrading storage tier (Standard to Premium)

### Availability Drop (Sev 1)
**Condition:** Availability < 99.9%
**Response:**
1. Check Azure Service Health for storage outages
2. Review storage account network rules (might be blocking legitimate traffic)
3. Check for failed requests in storage diagnostics

## General Alerts

### Resource Health (Sev 1)
**Condition:** Any resource status changes to Degraded or Unavailable
**Response:**
1. Check Azure Service Health dashboard
2. Identify which resource is affected
3. If it is an Azure platform issue, monitor the incident in Service Health
4. If it is resource-specific, investigate the resource's metrics and logs

### Service Health (Sev 1)
**Condition:** Azure service incident affecting your region
**Response:**
1. This is an Azure platform issue, not your configuration
2. Check the Service Health incident for updates
3. If critical, activate your disaster recovery plan
4. Communicate status to stakeholders

### Budget Exceeded (Sev 2)
**Condition:** Monthly spend exceeds 80% or 100% of budget
**Response:**
1. Review Cost Management + Billing in Azure Portal
2. Identify unexpected cost spikes
3. Check for forgotten dev/test resources
4. Look for unattached disks, stopped VMs still incurring costs

## KQL Queries for Investigation

After an alert fires, use these queries in Log Analytics:

### Find recent errors
```kql
AzureDiagnostics
| where TimeGenerated > ago(1h)
| where Level == "Error" or Level == "Warning"
| summarize count() by Resource, Level
| order by count_ desc
```

### VM performance
```kql
Perf
| where TimeGenerated > ago(1h)
| where ObjectName == "Processor" and CounterName == "% Processor Time"
| summarize AvgCPU = avg(CounterValue) by Computer, bin(TimeGenerated, 5m)
| render timechart
```

### Storage transactions
```kql
StorageTableLogs
| where TimeGenerated > ago(1h)
| where StatusCode >= 400
| summarize count() by StatusCode, OperationName
| order by count_ desc
```
