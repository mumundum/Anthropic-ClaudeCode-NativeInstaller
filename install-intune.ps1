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

    $installDirectory = Join-Path $env:USERPROFILE '.local\bin'
    $installedBinary = Join-Path $installDirectory 'claude.exe'
    $stagedBinary = Join-Path $installDirectory ('.claude-' + [guid]::NewGuid().ToString('N') + '.tmp')
    New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null

    try {
        Write-Output "Installing Claude Code $($config.version) for $env:USERNAME without a network download..."
        Copy-Item -LiteralPath $binaryPath -Destination $stagedBinary
        $stagedHash = (Get-FileHash -LiteralPath $stagedBinary -Algorithm SHA256).Hash
        if ($stagedHash -ne $config.sha256) {
            throw 'Staged Claude Code binary failed SHA-256 verification.'
        }

        Move-Item -LiteralPath $stagedBinary -Destination $installedBinary -Force
    }
    finally {
        if (Test-Path -LiteralPath $stagedBinary) {
            Remove-Item -LiteralPath $stagedBinary -Force
        }
    }

    $installedVersion = & $installedBinary --version
    $versionExitCode = $LASTEXITCODE
    if ($versionExitCode -ne 0 -or $installedVersion -notmatch "^$([regex]::Escape($config.version))\s") {
        throw "Installed version check failed. Expected $($config.version); got '$installedVersion'."
    }

    $userPath = [Environment]::GetEnvironmentVariable('Path', [EnvironmentVariableTarget]::User)
    $pathEntries = @($userPath -split ';' | Where-Object { $_ })
    if (-not ($pathEntries | Where-Object { $_.TrimEnd('\') -ieq $installDirectory.TrimEnd('\') })) {
        $updatedPath = (@($pathEntries) + $installDirectory) -join ';'
        [Environment]::SetEnvironmentVariable('Path', $updatedPath, [EnvironmentVariableTarget]::User)
        New-Item -ItemType File -Path (Join-Path $installDirectory '.claude-intune-path-added') -Force | Out-Null
        Write-Output 'Added Claude Code to the user PATH. Open a new terminal to use the claude command.'
    }

    Write-Output "Claude Code $($config.version) installed successfully."
}
finally {
    Stop-Transcript | Out-Null
}
