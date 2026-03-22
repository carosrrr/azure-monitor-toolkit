<#
.SYNOPSIS
    Enables Azure Monitor diagnostic settings on all supported resources
    in a resource group, sending logs to a Log Analytics Workspace.

.PARAMETER ResourceGroupName
    Resource group containing resources to enable diagnostics on.

.PARAMETER WorkspaceId
    Full resource ID of the Log Analytics Workspace.

.EXAMPLE
    .\Set-DiagnosticSettings.ps1 -ResourceGroupName "rg-myproject-prod" `
        -WorkspaceId "/subscriptions/.../providers/.../workspaces/log-prod"

.AUTHOR
    Caio Santana - https://github.com/carosrrr
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$WorkspaceId
)

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Azure Monitor - Diagnostic Settings" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""

$enabled = 0
$skipped = 0
$failed = 0

# Get all resources in the resource group
$resources = Get-AzResource -ResourceGroupName $ResourceGroupName

Write-Host "  Found $($resources.Count) resources in $ResourceGroupName" -ForegroundColor DarkGray
Write-Host ""

foreach ($resource in $resources) {
    $resourceId = $resource.ResourceId
    $resourceName = $resource.Name
    $resourceType = $resource.ResourceType

    # Check if diagnostic settings are supported
    $diagCategories = $null
    try {
        $diagCategories = Get-AzDiagnosticSettingCategory -ResourceId $resourceId -ErrorAction Stop
    } catch {
        # Resource doesn't support diagnostic settings
        continue
    }

    if (-not $diagCategories -or $diagCategories.Count -eq 0) {
        continue
    }

    # Check if already configured
    $existing = Get-AzDiagnosticSetting -ResourceId $resourceId -ErrorAction SilentlyContinue
    $alreadyConfigured = $existing | Where-Object { $_.WorkspaceId -eq $WorkspaceId }

    if ($alreadyConfigured) {
        Write-Host "  [SKIP] $resourceName ($resourceType) - already configured" -ForegroundColor DarkGray
        $skipped++
        continue
    }

    # Build log and metric settings
    $logSettings = @()
    $metricSettings = @()

    foreach ($cat in $diagCategories) {
        if ($cat.CategoryType -eq "Logs") {
            $logSettings += New-AzDiagnosticSettingLogSettingsObject `
                -Category $cat.Name `
                -Enabled $true
        } elseif ($cat.CategoryType -eq "Metrics") {
            $metricSettings += New-AzDiagnosticSettingMetricSettingsObject `
                -Category $cat.Name `
                -Enabled $true
        }
    }

    # Apply diagnostic setting
    try {
        $params = @{
            Name               = "diag-to-loganalytics"
            ResourceId         = $resourceId
            WorkspaceId        = $WorkspaceId
        }

        if ($logSettings.Count -gt 0) {
            $params.Log = $logSettings
        }
        if ($metricSettings.Count -gt 0) {
            $params.Metric = $metricSettings
        }

        New-AzDiagnosticSetting @params -ErrorAction Stop | Out-Null

        $catCount = $logSettings.Count + $metricSettings.Count
        Write-Host "  [OK] $resourceName ($resourceType) - $catCount categories" -ForegroundColor Green
        $enabled++
    } catch {
        Write-Host "  [FAIL] $resourceName - $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}

# Summary
Write-Host ""
Write-Host "========================================================" -ForegroundColor Green
Write-Host "  Diagnostic Settings: $enabled enabled, $skipped skipped, $failed failed" -ForegroundColor Green
Write-Host "  Logs sent to: $WorkspaceId" -ForegroundColor DarkGray
Write-Host "========================================================" -ForegroundColor Green
Write-Host ""
