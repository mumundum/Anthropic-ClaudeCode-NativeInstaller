$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.User.Value -eq 'S-1-5-18') {
    throw 'Run this uninstall in the Intune user context, not as SYSTEM.'
}

$installDirectory = Join-Path $env:USERPROFILE '.local\bin'
$installedBinary = Join-Path $installDirectory 'claude.exe'
if (Test-Path -LiteralPath $installedBinary) {
    Remove-Item -LiteralPath $installedBinary -Force
}

$pathMarker = Join-Path $installDirectory '.claude-intune-path-added'
if (Test-Path -LiteralPath $pathMarker) {
    $userPath = [Environment]::GetEnvironmentVariable('Path', [EnvironmentVariableTarget]::User)
    $pathEntries = @($userPath -split ';' | Where-Object { $_ })
    $updatedPath = @($pathEntries | Where-Object { $_.TrimEnd('\') -ine $installDirectory.TrimEnd('\') }) -join ';'
    if ($updatedPath -ne $userPath) {
        [Environment]::SetEnvironmentVariable('Path', $updatedPath, [EnvironmentVariableTarget]::User)
    }
    Remove-Item -LiteralPath $pathMarker -Force
}

Write-Output 'Claude Code executable removed. User settings and history were preserved.'
