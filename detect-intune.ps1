$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$expectedFileVersion = '2.1.337.0'
$installedBinary = Join-Path $env:USERPROFILE '.local\bin\claude.exe'

if (-not (Test-Path -LiteralPath $installedBinary -PathType Leaf)) {
    exit 1
}

$installedFileVersion = (Get-Item -LiteralPath $installedBinary).VersionInfo.FileVersion
if ($installedFileVersion -ne $expectedFileVersion) {
    exit 1
}

Write-Output "Claude Code $expectedFileVersion detected."
exit 0
