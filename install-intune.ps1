$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$transcriptPath = Join-Path $env:TEMP 'ClaudeCode-Intune-install.log'
Start-Transcript -Path $transcriptPath -Append -Force | Out-Null
try {
    Write-Output "Detailed install log: $transcriptPath"

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    if ($identity.User.Value -eq 'S-1-5-18') {
        throw 'Install this package in the Intune user context, not as SYSTEM.'
    }

    $configPath = Join-Path $PSScriptRoot 'intune-package.json'
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    $binaryPath = Join-Path $PSScriptRoot 'claude.exe'

    if (-not [Environment]::Is64BitOperatingSystem) {
        throw 'Claude Code requires 64-bit Windows.'
    }
    if (-not (Test-Path -LiteralPath $binaryPath -PathType Leaf)) {
        throw "Package binary not found: $binaryPath"
    }

    $fileVersion = (Get-Item -LiteralPath $binaryPath).VersionInfo.FileVersion
    if ($fileVersion -ne $config.fileVersion) {
        throw "Unexpected binary version '$fileVersion'; expected '$($config.fileVersion)'."
    }

    $signature = Get-AuthenticodeSignature -FilePath $binaryPath
    if ($signature.Status -ne [System.Management.Automation.SignatureStatus]::Valid -or
        $signature.SignerCertificate.Subject -notlike "*$($config.signer)*") {
        throw "Binary signature is not valid for $($config.signer)."
    }

    $actualHash = (Get-FileHash -LiteralPath $binaryPath -Algorithm SHA256).Hash
    if ($actualHash -ne $config.sha256) {
        throw 'Package binary SHA-256 does not match intune-package.json.'
    }

    Write-Output "Installing Claude Code $($config.version) for $env:USERNAME..."
    & $binaryPath install $config.version
    $installExitCode = $LASTEXITCODE
    if ($installExitCode -ne 0) {
        throw "Claude Code install failed with exit code $installExitCode."
    }

    $installedBinary = Join-Path $env:USERPROFILE '.local\bin\claude.exe'
    if (-not (Test-Path -LiteralPath $installedBinary -PathType Leaf)) {
        throw "Install completed but the expected launcher was not found: $installedBinary"
    }

    $installedVersion = & $installedBinary --version
    $versionExitCode = $LASTEXITCODE
    if ($versionExitCode -ne 0 -or $installedVersion -notmatch "^$([regex]::Escape($config.version))\s") {
        throw "Installed version check failed. Expected $($config.version); got '$installedVersion'."
    }

    Write-Output "Claude Code $($config.version) installed successfully."
}
finally {
    Stop-Transcript | Out-Null
}
