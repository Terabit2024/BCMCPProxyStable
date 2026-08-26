# Windows GUI installer

1. Download the `BCMCPProxyStable-Installer.zip` asset from the latest GitHub Release.
2. Extract the ZIP.
3. Double-click `Setup.cmd`.
4. Enter the Microsoft Entra tenant/client IDs and Business Central environment/company.
5. Complete sign-in only on the official Microsoft device-login page opened by the installer.

The installer requires no administrator rights, Python, or preinstalled .NET runtime. It downloads the latest self-contained Windows package, verifies its SHA-256 checksum, copies it under `%LOCALAPPDATA%`, backs up and merges `claude_desktop_config.json`, and restarts Claude Desktop.

The short-lived device code is shown and copied to the clipboard. Passwords and access tokens are never read or stored by the installer.

Read the [Complete Windows Installation Tutorial](https://github.com/Terabit2024/BCMCPProxyStable/blob/main/INSTALLATION_TUTORIAL.md) for field-by-field instructions, Microsoft Entra preparation, verification, and troubleshooting.
