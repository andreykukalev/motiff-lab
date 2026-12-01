#Requires -Version 5.1
<#
.SYNOPSIS
  Players sign in with their email and a password instead of a code sent by email (decision record 0014, item 10;
  Andrei, 2026-12-01), once. Running it again is safe.

.DESCRIPTION
  A sign-in by email code gives tokens that renew for 24 hours only, so the iPad asks to sign in again every day; a
  password gives 90 days. In the sign-in tenant this:
    1. sets the flow 'Motiff Lab sign-in' to Email with password: new players sign up with their email, a code to
       confirm it and a password, and sign in with the password;
    2. turns the Email OTP method on, which sends the code of «Forgot password?» on the sign-in page.
  Players who signed up with a code keep signing in with a code: External ID changes the method for new players only.
  setup.ps1 does the same for a new tenant; this script is for the tenant set up before, and needs no subscription.
  Undo (new players only): the flow's Identity providers, Email one-time passcode, in the Entra admin center.

.EXAMPLE
  .\infra\azure\password-signin.ps1
.PARAMETER Domain
  The sign-in tenant's domain, as in setup.ps1: players sign in on <Domain>.ciamlogin.com.
.PARAMETER Yes
  Goes ahead without asking.
#>
param([ValidatePattern('^[a-z0-9]{1,26}$')][string]$Domain = 'motifflab', [switch]$Yes)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MotiffAzure.psm1') -Force

$FlowName = 'Motiff Lab sign-in'
Assert-MotiffCommand -Name 'az' -Hint 'Install the Azure CLI (winget install Microsoft.AzureCLI), then reopen the terminal.'

Write-MotiffStep "Sign-in tenant $Domain"
# The tenant's id is in its public sign-in configuration; nothing needs a subscription.
$configuration = Invoke-RestMethod -UseBasicParsing -Uri "https://$Domain.ciamlogin.com/$Domain.onmicrosoft.com/v2.0/.well-known/openid-configuration"
if ("$($configuration.issuer)" -notmatch '([0-9a-fA-F-]{36})') { throw "No tenant answers on $Domain.ciamlogin.com." }
$tenantId = $Matches[1]
Write-MotiffInfo "Tenant ID: $tenantId"
$token = Get-MotiffGraphToken -TenantId $tenantId

Write-MotiffStep 'What this changes'
Write-MotiffInfo "  - the flow '$FlowName': new players sign up and sign in with their email and a password, not a code"
Write-MotiffInfo '  - the Email OTP method on for all users: it sends the code of «Forgot password?» (and of those who sign in with a code)'
Write-MotiffInfo 'Players who signed up with a code keep signing in with a code.'
if (-not $Yes) {
  $answer = Read-Host '    Go ahead? [y/N]'
  if ($answer -notmatch '^(y|yes)$') { Write-MotiffInfo 'Nothing was changed.'; return }
}

Write-MotiffStep "Sign-in flow '$FlowName'"
$flows = Invoke-MotiffGraph -Token $token -Method GET -Path '/identity/authenticationEventsFlows' -AllowForbidden
if ("$flows" -eq 'forbidden') {
  Write-MotiffWarn 'The Azure CLI may not change sign-in flows here. Do this once by hand:'
  Write-MotiffInfo "  $(Get-MotiffPasswordFlowByHand -FlowName $FlowName)"
}
else {
  $flow = @(@(Get-MotiffField $flows 'value') | Where-Object { $_ -and "$($_.displayName)" -ceq $FlowName })
  if ($flow.Count -ne 1) { throw "Expected one sign-in flow named '$FlowName' in the sign-in tenant, found $($flow.Count). Run setup.ps1 first." }
  Set-MotiffPasswordSignIn -Token $token -Flow $flow[0]
}
Set-MotiffPasswordReset -Token $token -TenantId $tenantId
