param(
    [Parameter(Mandatory = $true)]
    [string]$IntuneWinAppUtilPath,

    [Parameter(Mandatory = $true)]
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$toolPath = (Resolve-Path -LiteralPath $IntuneWinAppUtilPath).Path
$toolSignature = Get-AuthenticodeSignature -FilePath $toolPath
if ($toolSignature.Status -ne [System.Management.Automation.SignatureStatus]::Valid -or
    $toolSignature.SignerCertificate.Subject -notlike '*Microsoft Corporation*') {
    throw 'IntuneWinAppUtil must have a valid Microsoft Corporation Authenticode signature.'
}

$configPath = Join-Path $PSScriptRoot 'intune-package.json'
$config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$binaryPath = Join-Path $PSScriptRoot 'claude.exe'
if (-not (Test-Path -LiteralPath $binaryPath -PathType Leaf)) {
    throw "Package binary not found: $binaryPath"
}

$binaryVersion = (Get-Item -LiteralPath $binaryPath).VersionInfo.FileVersion
$binaryHash = (Get-FileHash -LiteralPath $binaryPath -Algorithm SHA256).Hash
$binarySignature = Get-AuthenticodeSignature -FilePath $binaryPath
if ($binaryVersion -ne $config.fileVersion -or
    $binaryHash -ne $config.sha256 -or
    $binarySignature.Status -ne [System.Management.Automation.SignatureStatus]::Valid -or
    $binarySignature.SignerCertificate.Subject -notlike "*$($config.signer)*") {
    throw 'Claude Code binary does not match the pinned version, hash, and signer in intune-package.json.'
}

$outputPath = [System.IO.Path]::GetFullPath($OutputDirectory)
if (-not (Test-Path -LiteralPath $outputPath)) {
    New-Item -ItemType Directory -Path $outputPath -Force | Out-Null
}
$packagePath = Join-Path $outputPath 'install-intune.intunewin'
if (Test-Path -LiteralPath $packagePath) {
    throw "Refusing to overwrite existing package: $packagePath"
}

$stagePath = Join-Path $env:TEMP ('ClaudeCodeIntune_' + [guid]::NewGuid().ToString('N'))
$stageFiles = @(
    'claude.exe',
    'intune-package.json',
    'install-intune.ps1',
    'detect-intune.ps1',
    'uninstall-intune.ps1'
)

New-Item -ItemType Directory -Path $stagePath | Out-Null
try {
    foreach ($file in $stageFiles) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $stagePath
    }

    & $toolPath -c $stagePath -s 'install-intune.ps1' -o $outputPath -q
    $packagerExitCode = $LASTEXITCODE
    if ($packagerExitCode -ne 0) {
        throw "IntuneWinAppUtil failed with exit code $packagerExitCode."
    }
    if (-not (Test-Path -LiteralPath $packagePath -PathType Leaf)) {
        throw "IntuneWinAppUtil succeeded but did not create $packagePath."
    }

    Write-Output "Created $packagePath"
}
finally {
    Remove-Item -LiteralPath $stagePath -Recurse -Force
}
