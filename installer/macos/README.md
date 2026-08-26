# macOS installer

1. Download `BCMCPProxyStable-macOS-Installer.zip` from the latest GitHub Release.
2. Extract it in Finder.
3. Control-click `Setup.command`, choose **Open**, and approve it if macOS shows the unidentified-developer warning.
4. Enter the Microsoft Entra tenant/client IDs and the exact Business Central environment/company values.
5. Complete authentication only on the official Microsoft device-login page.

The installer automatically selects Apple Silicon (`arm64`) or Intel (`x64`), downloads the matching self-contained package, verifies its SHA-256 checksum, and installs it under `~/Library/Application Support/BcMCPProxyStable/`. It backs up and merges `~/Library/Application Support/Claude/claude_desktop_config.json`, preserves unrelated MCP servers, and restarts Claude Desktop.

No Python, separately installed .NET runtime, administrator password, client secret, or access token is required.

This public release is not Apple-notarized. Verify that it came from `Terabit2024/BCMCPProxyStable` and review `SHA256SUMS.txt` before approving it in macOS.

Read the [Complete macOS Installation Tutorial](https://github.com/Terabit2024/BCMCPProxyStable/blob/main/MACOS_INSTALLATION_TUTORIAL.md) for preparation, installation, verification, and troubleshooting.
