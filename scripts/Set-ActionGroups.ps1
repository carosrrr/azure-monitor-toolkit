<#
.SYNOPSIS
    Creates Azure Monitor Action Groups for alert notifications.

.PARAMETER ResourceGroupName
    Resource group to create the action groups in.

.PARAMETER EmailAddress
    Primary email for notifications.

.PARAMETER SmsPhone
    Phone number for SMS alerts (optional, format: +5516999999999).

.PARAMETER WebhookUri
    Webhook URL for Slack/Teams integration (optional).

.EXAMPLE
    .\Set-ActionGroups.ps1 -ResourceGroupName "rg-monitoring" -EmailAddress "team@company.com"

.AUTHOR
    Caio Santana - https://github.com/carosrrr
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$EmailAddress,

    [string]$SmsPhone,
    [string]$WebhookUri,
    [string]$Location = "eastus"
)

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Azure Monitor - Action Group Setup" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""

# Ensure resource group exists
$rg = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue
if (-not $rg) {
    Write-Host "  Creating resource group: $ResourceGroupName" -ForegroundColor Yellow
    New-AzResourceGroup -Name $ResourceGroupName -Location $Location | Out-Null
}

# --- Critical Action Group (email + SMS) ---
Write-Host "  Creating action group: ag-critical..." -ForegroundColor Yellow

$emailReceiver = New-AzActionGroupEmailReceiverObject `
    -Name "email-primary" `
    -EmailAddress $EmailAddress

$receivers = @($emailReceiver)

if ($SmsPhone) {
    # Extract country code and number
    $countryCode = "55"  # Brazil default
    $phone = $SmsPhone -replace '^\+', ''
    if ($phone.Length -gt 11) {
        $countryCode = $phone.Substring(0, $phone.Length - 11)
        $phone = $phone.Substring($phone.Length - 11)
    }

    $smsReceiver = New-AzActionGroupSmsReceiverObject `
        -Name "sms-oncall" `
        -CountryCode $countryCode `
        -PhoneNumber $phone

    Write-Host "  Adding SMS receiver: $SmsPhone" -ForegroundColor DarkGray
}

$agCriticalParams = @{
    Name              = "ag-critical"
    ResourceGroupName = $ResourceGroupName
    ShortName         = "critical"
    EmailReceiver     = @($emailReceiver)
    Enabled           = $true
}

if ($SmsPhone) {
    $agCriticalParams.SmsReceiver = @($smsReceiver)
}

$agCritical = New-AzActionGroup @agCriticalParams
Write-Host "  [OK] ag-critical created" -ForegroundColor Green

# --- Warning Action Group (email only) ---
Write-Host "  Creating action group: ag-warning..." -ForegroundColor Yellow

$agWarning = New-AzActionGroup `
    -Name "ag-warning" `
    -ResourceGroupName $ResourceGroupName `
    -ShortName "warning" `
    -EmailReceiver @($emailReceiver) `
    -Enabled $true

Write-Host "  [OK] ag-warning created" -ForegroundColor Green

# --- Webhook Action Group (Slack/Teams) ---
if ($WebhookUri) {
    Write-Host "  Creating action group: ag-webhook..." -ForegroundColor Yellow

    $webhookReceiver = New-AzActionGroupWebhookReceiverObject `
        -Name "slack-webhook" `
        -ServiceUri $WebhookUri

    $agWebhook = New-AzActionGroup `
        -Name "ag-webhook" `
        -ResourceGroupName $ResourceGroupName `
        -ShortName "webhook" `
        -WebhookReceiver @($webhookReceiver) `
        -Enabled $true

    Write-Host "  [OK] ag-webhook created" -ForegroundColor Green
}

# Summary
Write-Host ""
Write-Host "========================================================" -ForegroundColor Green
Write-Host "  Action Groups Created:" -ForegroundColor Green
Write-Host "  - ag-critical (email" -NoNewline -ForegroundColor DarkGray
if ($SmsPhone) { Write-Host " + SMS" -NoNewline -ForegroundColor DarkGray }
Write-Host ")" -ForegroundColor DarkGray
Write-Host "  - ag-warning (email)" -ForegroundColor DarkGray
if ($WebhookUri) { Write-Host "  - ag-webhook (Slack/Teams)" -ForegroundColor DarkGray }
Write-Host ""
Write-Host "  Resource Group: $ResourceGroupName" -ForegroundColor DarkGray
Write-Host "  Use the action group IDs with Set-AlertRules.ps1" -ForegroundColor DarkGray
Write-Host "========================================================" -ForegroundColor Green
Write-Host ""
