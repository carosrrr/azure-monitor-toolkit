<#
.SYNOPSIS
    Creates Azure Monitor metric alert rules for VMs, Storage, and general resources.

.PARAMETER ResourceGroupName
    Resource group containing the resources to monitor.

.PARAMETER ActionGroupId
    Resource ID of the action group for notifications.

.PARAMETER ConfigPath
    Path to alert-rules.json config file (optional, uses defaults if not provided).

.EXAMPLE
    .\Set-AlertRules.ps1 -ResourceGroupName "rg-myproject-prod" `
        -ActionGroupId "/subscriptions/.../providers/.../actionGroups/ag-critical"

.AUTHOR
    Caio Santana - https://github.com/carosrrr
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$ActionGroupId,

    [string]$ConfigPath
)

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Azure Monitor - Alert Rules Setup" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""

# Load config or use defaults
if ($ConfigPath -and (Test-Path $ConfigPath)) {
    $alertConfig = Get-Content $ConfigPath | ConvertFrom-Json
    Write-Host "  Loaded config from: $ConfigPath" -ForegroundColor DarkGray
} else {
    $alertConfig = $null
    Write-Host "  Using default alert thresholds" -ForegroundColor DarkGray
}

$created = 0
$skipped = 0

# --- Helper function ---
function New-MetricAlertSafe {
    param(
        [string]$Name,
        [string]$Description,
        [string]$ResourceId,
        [string]$MetricName,
        [string]$Operator,
        [double]$Threshold,
        [string]$TimeAggregation,
        [int]$Severity,
        [string]$WindowSize = "PT5M",
        [string]$Frequency = "PT1M"
    )

    $existingAlert = Get-AzMetricAlertRuleV2 -ResourceGroupName $ResourceGroupName -Name $Name -ErrorAction SilentlyContinue
    if ($existingAlert) {
        Write-Host "  [SKIP] $Name (already exists)" -ForegroundColor DarkGray
        $script:skipped++
        return
    }

    $condition = New-AzMetricAlertRuleV2Criteria `
        -MetricName $MetricName `
        -Operator $Operator `
        -Threshold $Threshold `
        -TimeAggregation $TimeAggregation

    $actionGroupRef = New-AzMetricAlertRuleV2ActionGroup -ActionGroupId $ActionGroupId

    Add-AzMetricAlertRuleV2 `
        -Name $Name `
        -ResourceGroupName $ResourceGroupName `
        -TargetResourceId $ResourceId `
        -Description $Description `
        -Severity $Severity `
        -WindowSize (New-TimeSpan -Minutes ([int]($WindowSize -replace '[^0-9]',''))) `
        -Frequency (New-TimeSpan -Minutes ([int]($Frequency -replace '[^0-9]',''))) `
        -Condition $condition `
        -ActionGroup $actionGroupRef

    Write-Host "  [OK] $Name (severity: $Severity)" -ForegroundColor Green
    $script:created++
}

# --- VM Alerts ---
Write-Host ""
Write-Host "--- VM Alert Rules ---" -ForegroundColor Yellow

$vms = Get-AzVM -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
if ($vms) {
    foreach ($vm in $vms) {
        $vmId = $vm.Id
        $vmName = $vm.Name
        Write-Host "  VM: $vmName" -ForegroundColor DarkGray

        # High CPU
        New-MetricAlertSafe `
            -Name "alert-cpu-high-$vmName" `
            -Description "CPU usage above 80% for 5 minutes on $vmName" `
            -ResourceId $vmId `
            -MetricName "Percentage CPU" `
            -Operator "GreaterThan" `
            -Threshold 80 `
            -TimeAggregation "Average" `
            -Severity 2

        # Critical CPU
        New-MetricAlertSafe `
            -Name "alert-cpu-critical-$vmName" `
            -Description "CPU usage above 95% for 5 minutes on $vmName" `
            -ResourceId $vmId `
            -MetricName "Percentage CPU" `
            -Operator "GreaterThan" `
            -Threshold 95 `
            -TimeAggregation "Average" `
            -Severity 1
    }
} else {
    Write-Host "  No VMs found in $ResourceGroupName" -ForegroundColor DarkGray
}

# --- Storage Alerts ---
Write-Host ""
Write-Host "--- Storage Alert Rules ---" -ForegroundColor Yellow

$storageAccounts = Get-AzStorageAccount -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
if ($storageAccounts) {
    foreach ($sa in $storageAccounts) {
        $saId = $sa.Id
        $saName = $sa.StorageAccountName
        Write-Host "  Storage: $saName" -ForegroundColor DarkGray

        # High latency
        New-MetricAlertSafe `
            -Name "alert-latency-$saName" `
            -Description "E2E latency above 1000ms on $saName" `
            -ResourceId $saId `
            -MetricName "SuccessE2ELatency" `
            -Operator "GreaterThan" `
            -Threshold 1000 `
            -TimeAggregation "Average" `
            -Severity 2

        # Availability drop
        New-MetricAlertSafe `
            -Name "alert-availability-$saName" `
            -Description "Availability below 99.9% on $saName" `
            -ResourceId $saId `
            -MetricName "Availability" `
            -Operator "LessThan" `
            -Threshold 99.9 `
            -TimeAggregation "Average" `
            -Severity 1
    }
} else {
    Write-Host "  No Storage Accounts found in $ResourceGroupName" -ForegroundColor DarkGray
}

# --- Resource Health Alert (subscription-level) ---
Write-Host ""
Write-Host "--- Resource Health Alert ---" -ForegroundColor Yellow

$subscription = (Get-AzContext).Subscription.Id
$healthAlertName = "alert-resource-health"

$existingHealth = Get-AzActivityLogAlert -ResourceGroupName $ResourceGroupName -Name $healthAlertName -ErrorAction SilentlyContinue
if (-not $existingHealth) {
    try {
        $scope = "/subscriptions/$subscription"
        # Using Az CLI for activity log alerts (simpler syntax)
        az monitor activity-log alert create `
            --name $healthAlertName `
            --resource-group $ResourceGroupName `
            --scope $scope `
            --condition "category=ResourceHealth and resourceHealth.current=Degraded or resourceHealth.current=Unavailable" `
            --action-group $ActionGroupId `
            --description "Alert when resources become unhealthy" 2>$null

        Write-Host "  [OK] $healthAlertName (subscription-level)" -ForegroundColor Green
        $created++
    } catch {
        Write-Host "  [WARN] Could not create resource health alert: $($_.Exception.Message)" -ForegroundColor Yellow
    }
} else {
    Write-Host "  [SKIP] $healthAlertName (already exists)" -ForegroundColor DarkGray
    $skipped++
}

# Summary
Write-Host ""
Write-Host "========================================================" -ForegroundColor Green
Write-Host "  Alert Rules: $created created, $skipped skipped" -ForegroundColor Green
Write-Host "========================================================" -ForegroundColor Green
Write-Host ""
