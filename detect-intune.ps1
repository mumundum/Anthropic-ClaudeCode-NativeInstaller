$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$configPath = Join-Path $PSScriptRoot 'intune-package.json'
$config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$installedBinary = Join-Path $env:USERPROFILE '.local\bin\claude.exe'

if (-not (Test-Path -LiteralPath $installedBinary -PathType Leaf)) {
    exit 1
}

$installedVersion = & $installedBinary --version
if ($LASTEXITCODE -ne 0 -or $installedVersion -notmatch "^$([regex]::Escape($config.version))\s") {
    exit 1
}

Write-Output "Claude Code $($config.version) detected."
exit 0
