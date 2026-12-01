#Requires -Version 5.1
<#
.SYNOPSIS
  Makes the scan servers' probe key (version 1.8), once, or a new one with -Rotate. Running it again is safe.

.DESCRIPTION
  The live check of the scan servers sends a small public-domain PDF through the same job path as the iPad, with the
  probe key in place of a player's sign-in (src/backend/omr/app/probe.py). The key is one random value for both servers,
  Test (develop) and Main:
  1. it is kept as the GitHub repository secret SCAN_PROBE_KEY, which the check reads, and which the Scan server
     workflow passes to infra/scan.bicep (parameter probeKey), which puts it in the Container App as the secret
     probe-key, read as PROBE_KEY;
  2. a server gets a new key on its next deploy: re-run the Scan server workflow on develop, and on main (with your
     approval).
  When SCAN_PROBE_KEY already exists, nothing changes unless -Rotate is given. The key is shown only with -Show, and
  only when this run makes it: GitHub never gives a secret back. It never appears on a command line: gh reads it from
  a temporary file that is deleted at once.

.EXAMPLE
  .\infra\azure\scan-probe.ps1
.EXAMPLE
  .\infra\azure\scan-probe.ps1 -Rotate
#>
[CmdletBinding()]
param(
  [ValidatePattern('^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')][string]$Repository = 'andreykukalev/motiff-lab',
  # A new key in place of the one there is: the servers take it on their next deploy, and the old one stops working then.
  [switch]$Rotate,
  # Prints the new key, for trying the probe by hand.
  [switch]$Show
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MotiffAzure.psm1') -Force

$SecretName = 'SCAN_PROBE_KEY'
Assert-MotiffCommand -Name 'gh' -Hint 'Install the GitHub CLI (winget install GitHub.cli), then reopen the terminal.'

Write-MotiffStep "GitHub secret $SecretName on $Repository"
$secrets = @(Invoke-MotiffGh @('secret', 'list', '--repo', $Repository, '--json', 'name') | ConvertFrom-MotiffJson)
if (($secrets | Where-Object { $_.name -eq $SecretName }) -and -not $Rotate) {
  Write-MotiffInfo "$SecretName is already set; nothing changed. -Rotate makes a new key."
  return
}

# 32 random bytes, URL-safe base64 without padding: 43 characters (the server takes no key shorter than 32).
$bytes = New-Object byte[] 32
$random = [Security.Cryptography.RandomNumberGenerator]::Create()
try { $random.GetBytes($bytes) } finally { $random.Dispose() }
$key = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')

$file = Join-Path ([IO.Path]::GetTempPath()) "motiff-$([guid]::NewGuid().ToString('N')).env"
try {
  [IO.File]::WriteAllText($file, "$SecretName=$key`n", (New-Object System.Text.UTF8Encoding $false))
  Invoke-MotiffGh @('secret', 'set', '--repo', $Repository, '--env-file', $file) | Out-Null
}
finally {
  Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
}
Write-MotiffInfo "$SecretName holds $(if ($Rotate) { 'a new' } else { 'the' }) probe key$(if (-not $Show) { ' (not shown: -Show prints a new key)' })."
Write-MotiffInfo 'The servers take it on their next deploy: re-run the Scan server workflow on develop, then on main and approve it.'
Write-MotiffInfo 'Until then the live check is refused with "The probe key is not valid." (401).'
if ($Show) { Write-Host $key }
