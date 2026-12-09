# Intune package: Anthropic-ClaudeCode-NativeInstaller

This package installs the bundled Claude Code executable per user without
downloading anything during installation. The included binary is pinned by
version, Authenticode signer, and SHA-256 in `intune-package.json`. It targets
x64 Windows; do not assign it to ARM64 devices. Claude Code still needs access
to Anthropic services when users run it.

## Create the `.intunewin` file

Download Microsoft's [Win32 Content Prep Tool](https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool).
The packaging script verifies its Microsoft signature, stages only the required
files in a temporary directory, and keeps the `.intunewin` output separate from
the repository source.

```powershell
.\package-intune.ps1 `
  -IntuneWinAppUtilPath "C:\path\to\IntuneWinAppUtil.exe" `
  -OutputDirectory "C:\path\to\intune-output"
```

Upload the resulting `.intunewin` file as a Windows app (Win32) in Intune.
The installer writes a transcript to `%TEMP%\ClaudeCode-Intune-install.log`
for troubleshooting. On the affected user's device, check that file after a
failed install.

## Intune app settings

- **Install command:** `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-intune.ps1`
- **Uninstall command:** `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\uninstall-intune.ps1`
- **Install behavior:** User
- **Device architecture requirement:** x64
- **Detection rule:** Upload `detect-intune.ps1` as a custom detection script. Set **Run script as 32-bit process on 64-bit clients** to **No**. The script checks the installed executable's file version and is standalone; it does not need `intune-package.json` alongside it.
- **Assignment:** Assign to user groups, since the native installation is per-user.

The installer puts the verified executable in `%USERPROFILE%\.local\bin` and
adds that directory to the user's PATH; users should open a new terminal after
installation. The uninstall removes that executable and its PATH entry. It
intentionally leaves existing version files, `.claude` settings, credentials,
and history untouched.

## Release updates

For each approved release, replace `claude.exe` with the official x64 binary and
update `version`, `fileVersion`, and `sha256` in `intune-package.json`. Verify
the expected Anthropic Authenticode signer before publishing, then rebuild and
upload the package. Update `expectedFileVersion` in `detect-intune.ps1` and
upload the updated detection script to Intune at the same time.

If Intune is the organization's update channel, enforce `DISABLE_UPDATES=1` in
Claude Code's managed settings so the app does not update outside Intune. See
[Anthropic's update controls](https://code.claude.com/docs/en/setup#disable-auto-updates).
The app also requires access to Anthropic services at runtime; see the
[enterprise network configuration](https://code.claude.com/docs/en/network-config).
