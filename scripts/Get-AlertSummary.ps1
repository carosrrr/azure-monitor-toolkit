<#
.SYNOPSIS
    Generates a summary report of all fired Azure Monitor alerts.

.PARAMETER ResourceGroupName
    Resource group to query alerts for (or leave empty for subscription-wide).

.PARAMETER Days
    Number of days to look back. Default: 7.

.EXAMPLE
    .\Get-AlertSummary.ps1 -Days 7
    .\Get-AlertSummary.ps1 -ResourceGroupName "rg-myproject-prod" -Days 30

.AUTHOR
    Caio Santana - https://github.com/carosrrr
#>

[CmdletBinding()]
param(
    [string]$ResourceGroupName,
    [int]$Days = 7
)

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Azure Monitor - Alert Summary (last $Days days)" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""

$startTime = (Get-Date).AddDays(-$Days).ToString("yyyy-MM-ddTHH:mm:ssZ")

# Fetch fired alerts
$alertParams = @{
    TimeRange = "custom"
    CustomTimeRange = "$startTime/$(Get-Date -Format 'yyyy-MM-ddTHH:mm:ssZ')"
}

if ($ResourceGroupName) {
    $alertParams.TargetResourceGroup = $ResourceGroupName
    Write-Host "  Scope: $ResourceGroupName" -ForegroundColor DarkGray
} else {
    Write-Host "  Scope: Entire subscription" -ForegroundColor DarkGray
}

try {
    $alerts = Get-AzAlert @alertParams -ErrorAction Stop
} catch {
    Write-Host "  Error fetching alerts: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Trying alternative method..." -ForegroundColor Yellow

    # Fallback: use Az CLI
    if ($ResourceGroupName) {
        $alertsJson = az monitor alert list --resource-group $ResourceGroupName 2>$null
    } else {
        $alertsJson = az monitor metrics alert list 2>$null
    }

    if ($alertsJson) {
        $alerts = $alertsJson | ConvertFrom-Json
    } else {
        $alerts = @()
    }
}

if (-not $alerts -or $alerts.Count -eq 0) {
    Write-Host ""
    Write-Host "  No alerts fired in the last $Days days." -ForegroundColor Green
    Write-Host ""
    return
}

# Categorize alerts
$critical = @($alerts | Where-Object { $_.Severity -eq "Sev1" -or $_.Severity -eq "1" })
$warning = @($alerts | Where-Object { $_.Severity -eq "Sev2" -or $_.Severity -eq "2" })
$info = @($alerts | Where-Object { $_.Severity -eq "Sev3" -or $_.Severity -eq "3" -or $_.Severity -eq "Sev4" -or $_.Severity -eq "4" })

$fired = @($alerts | Where-Object { $_.State -eq "Fired" -or $_.MonitorCondition -eq "Fired" })
$resolved = @($alerts | Where-Object { $_.State -eq "Resolved" -or $_.MonitorCondition -eq "Resolved" })

# Display summary
Write-Host "  Total alerts:   $($alerts.Count)" -ForegroundColor White
Write-Host "  Currently fired: $($fired.Count)" -ForegroundColor Red
Write-Host "  Resolved:        $($resolved.Count)" -ForegroundColor Green
Write-Host ""
Write-Host "  By severity:" -ForegroundColor White
Write-Host "    Critical (Sev1):  $($critical.Count)" -ForegroundColor Red
Write-Host "    Warning  (Sev2):  $($warning.Count)" -ForegroundColor Yellow
Write-Host "    Info     (Sev3+): $($info.Count)" -ForegroundColor DarkGray

# Show active (fired) alerts
if ($fired.Count -gt 0) {
    Write-Host ""
    Write-Host "--- Currently Fired Alerts ---" -ForegroundColor Red

    foreach ($alert in $fired) {
        $name = if ($alert.Name) { $alert.Name } else { $alert.AlertRule }
        $target = if ($alert.TargetResource) { $alert.TargetResource } else { "N/A" }
        $firedTime = if ($alert.StartDateTime) { $alert.StartDateTime } else { "Unknown" }

        Write-Host "  [FIRED] $name" -ForegroundColor Red
        Write-Host "          Resource: $target" -ForegroundColor DarkGray
        Write-Host "          Since:    $firedTime" -ForegroundColor DarkGray
        Write-Host ""
    }
}

# Show recently resolved
if ($resolved.Count -gt 0) {
    Write-Host "--- Recently Resolved ($($resolved.Count)) ---" -ForegroundColor Green
    $resolved | Select-Object -First 5 | ForEach-Object {
        $name = if ($_.Name) { $_.Name } else { $_.AlertRule }
        Write-Host "  [RESOLVED] $name" -ForegroundColor Green
    }
    if ($resolved.Count -gt 5) {
        Write-Host "  ... and $($resolved.Count - 5) more" -ForegroundColor DarkGray
    }
}

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""
