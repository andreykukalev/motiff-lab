#Requires -Version 5.1
<#
.SYNOPSIS
  Moves the develop environment's API to App Service, always on, once (decision record 0050). THIS COSTS MONEY.

.DESCRIPTION
  In the subscription that holds rg-motifflab-dev (Visual Studio Premium, shown as Claude Subscription), Poland Central:
  1. infra/budget.bicep: the budget motifflab-credit, which e-mails you at 80 % and 100 % of $150 a month for the whole
     subscription, other projects included; skipped when it is there;
  2. infra/app-service.bicep in rg-motifflab-dev: the App Service plan asp-motifflab-api-dev (B1, about $13 a month);
  3. the GitHub repository variables AZURE_DEV_APP_SERVICE and API_URL_DEV (identifiers, not secrets);
  4. the API workflow on develop, which puts the API onto the plan.
  The old API in Container Apps stays as it is and costs nothing while it sleeps; the scan server stays there, as before.
  No other resource is touched.
  A plan is billed by the hour from the moment it exists. Running this again is safe. To go back: infra/README.md,
  "Always on".

.EXAMPLE
  .\infra\azure\app-service.ps1
#>
[CmdletBinding()]
param(
  [string]$Subscription = 'a89940b5-fb2a-470e-95a4-5f71aa2c27e4',
  [ValidatePattern('^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')][string]$Repository = 'andreykukalev/motiff-lab',
  [string]$ResourceGroup = 'rg-motifflab-dev',
  [string]$Location = 'polandcentral',
  [switch]$Yes
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MotiffAzure.psm1') -Force

Assert-MotiffCommand -Name 'az' -Hint 'Install the Azure CLI (winget install Microsoft.AzureCLI), then reopen the terminal.'
Assert-MotiffCommand -Name 'gh' -Hint 'Install the GitHub CLI (winget install GitHub.cli), then reopen the terminal.'
# Signed in to GitHub before anything changes in Azure (as dev-env.ps1 does).
$null = Invoke-MotiffNative { & gh auth status 2>&1 }
if ($LASTEXITCODE -ne 0) {
  Write-MotiffInfo 'Signing in to GitHub...'
  Invoke-MotiffNative { & gh auth login --hostname github.com --git-protocol https --web }
  if ($LASTEXITCODE -ne 0) { throw 'GitHub sign-in failed.' }
}

Write-MotiffStep 'Signing in to Azure'
$account = Connect-MotiffAzure -Subscription $Subscription
$ArmArgs = @('--subscription', "$($account.id)")
$infra = Join-Path (Get-MotiffRepoRoot) 'infra'

Write-MotiffStep 'What this creates'
Write-MotiffInfo "In ${ResourceGroup}, billed from now on, whether or not it is used:"
Write-MotiffInfo '  - App Service plan asp-motifflab-api-dev, B1: about $13 a month'
Write-MotiffInfo "In the subscription: the budget motifflab-credit, e-mails to $($account.user.name) at 80 % and 100 % of `$150 a month"
Write-MotiffInfo "On ${Repository}: variables AZURE_DEV_APP_SERVICE, API_URL_DEV; then the API workflow on develop"
Write-MotiffInfo 'The old API and the scan server stay as they are.'
if (-not $Yes) {
  $answer = Read-Host '    Go ahead? [y/N]'
  if ($answer -notmatch '^(y|yes)$') { Write-MotiffInfo 'Nothing was changed.'; return }
}

Write-MotiffStep 'Budget'
$budgets = "https://management.azure.com/subscriptions/$($account.id)/providers/Microsoft.Consumption/budgets/motifflab-credit?api-version=2023-11-01"
if (Test-MotiffAz @('rest', '--method', 'get', '--url', $budgets)) {
  Write-MotiffInfo 'motifflab-credit is there already.'
}
else {
  try {
    Invoke-MotiffAz (@('deployment', 'sub', 'create', '--location', $Location, '--name', 'motifflab-budget',
        '--template-file', (Join-Path $infra 'budget.bicep'), '--parameters', "contactEmail=$($account.user.name)", '-o', 'none') + $ArmArgs) | Out-Null
    Write-MotiffInfo 'motifflab-credit made.'
  }
  catch {
    Write-MotiffWarn "The budget was not made: $_"
    Write-MotiffWarn 'The API does not need it. Make it by hand: https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/budgets'
  }
}

Write-MotiffStep 'App Service plan (about a minute)'
try {
  $outputs = Invoke-MotiffAz (@('deployment', 'group', 'create', '--resource-group', $ResourceGroup, '--name', 'app-service',
      '--template-file', (Join-Path $infra 'app-service.bicep'), '--query', 'properties.outputs', '-o', 'json') + $ArmArgs) | ConvertFrom-Json
}
catch {
  if ("$_" -match 'SubscriptionIsOverQuotaForSku|additional quota') {
    Write-MotiffWarn 'This subscription may not have App Service of this size in Poland Central yet: its quota is 0. The API was not moved.'
    Write-MotiffWarn 'Ask for quota 1 for B1 (App Service, Poland Central), then run this again:'
    Write-MotiffWarn 'https://portal.azure.com/#view/Microsoft_Azure_Capacity/QuotaMenuBlade/~/myQuotas'
  }
  throw
}
$apiUrl = "$($outputs.apiUrl.value)"

Write-MotiffStep 'GitHub variables'
foreach ($pair in @(
    @('API_URL_DEV', $apiUrl),
    @('AZURE_DEV_APP_SERVICE', 'true'))) {
  Invoke-MotiffGh @('variable', 'set', $pair[0], '--repo', $Repository, '--body', $pair[1]) | Out-Null
  Write-MotiffInfo "$($pair[0]) = $($pair[1])"
}

Write-MotiffStep 'Deploy'
Invoke-MotiffGh @('workflow', 'run', 'api.yml', '--repo', $Repository, '--ref', 'develop') | Out-Null
Write-MotiffInfo "The API workflow started on develop: https://github.com/$Repository/actions/workflows/api.yml"

Write-MotiffStep 'Done'
Write-MotiffInfo 'The API answers in about 10 minutes. The iPad app moves to it with a build whose Account.json names it.'
