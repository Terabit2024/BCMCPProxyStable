# Complete macOS Installation Tutorial

This guide installs **BC MCP Proxy Stable** on a Mac and connects it to Claude Desktop and Microsoft Dynamics 365 Business Central. The automated installer supports both Apple Silicon and Intel Macs and does not require Python, a separately installed .NET runtime, or administrator access.

## 1. Requirements

Before starting, make sure you have:

- macOS 12 Monterey or newer.
- Claude Desktop installed and signed in.
- Internet access to GitHub, Microsoft sign-in, and Business Central.
- A Microsoft account allowed to access the target Business Central environment and company.
- The Microsoft Entra Tenant ID and Application (Client) ID used by the BC MCP app registration.
- The exact Business Central environment and company names.
- `ConfigurationName` only if your Business Central MCP configuration defines one.

The Tenant ID and public Client ID can normally be reused from the old Python configuration for the same tenant. Each Mac user must still complete Microsoft sign-in with their own authorized account.

> Do not enter a password, client secret, access token, refresh token, or token-cache file into the installer. Authentication occurs only on Microsoft's official page.

## 2. Confirm the Microsoft Entra application

The app registration must support Device Code Flow:

1. Open the [Microsoft Azure portal](https://portal.azure.com/).
2. Go to **Microsoft Entra ID → App registrations → your BC MCP application**.
3. Under **Authentication**, add **Mobile and desktop applications** if it is not already present.
4. Enable the native-client redirect URI:

   ```text
   https://login.microsoftonline.com/common/oauth2/nativeclient
   ```

5. Enable **Allow public client flows**.
6. Confirm the required delegated Dynamics 365 Business Central permissions, normally `Financials.ReadWrite.All` and `user_impersonation`.
7. Grant administrator consent if your organization's policy requires it.

Microsoft Entra changes can take several minutes to become active.

## 3. Values requested by the installer

| Field | Meaning | Example |
|---|---|---|
| Tenant ID | Microsoft Entra tenant GUID | `11111111-2222-3333-4444-555555555555` |
| Client ID | Public Application (client) GUID | `aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee` |
| Environment | Exact Business Central environment | `Production` |
| Company name | Exact company name, including spaces | `ADVEN NEW` |
| ConfigurationName | Optional BC MCP configuration | `MCP BC App` |

The Client ID is not a client secret. If the old Claude entry contains these arguments, reuse the same values.

## 4. Download and verify the installer

1. Open the [latest GitHub Release](https://github.com/Terabit2024/BCMCPProxyStable/releases/latest).
2. Download:

   ```text
   BCMCPProxyStable-macOS-Installer.zip
   ```

3. Optionally download `SHA256SUMS.txt` from the same Release and verify the ZIP in Terminal:

   ```bash
   cd ~/Downloads
   shasum -a 256 BCMCPProxyStable-macOS-Installer.zip
   ```

4. Compare the displayed hash with the entry in `SHA256SUMS.txt`.
5. Double-click the ZIP to extract it.

This public package is not signed or notarized with an Apple Developer certificate. Only approve a package downloaded from the official `Terabit2024/BCMCPProxyStable` Release after verifying its origin and checksum.

## 5. Run the installer

1. Close Claude Desktop completely.
2. In Finder, open the extracted installer folder.
3. Control-click `Setup.command` and choose **Open**.
4. If macOS warns that the developer cannot be verified, confirm **Open**. If macOS blocks it, go to **System Settings → Privacy & Security**, verify the filename, and choose **Open Anyway**.
5. Complete the dialogs for Tenant ID, Client ID, Environment, Company name, and optional ConfigurationName.
6. Choose **Keep both** to retain the old Python MCP during testing. Choose **Remove old Python MCP** only if you are ready to remove the historical `bc-mcp-proxy-advennew` entry after successful login.

The installer automatically detects:

- Apple Silicon (`arm64`) and downloads the `macOS-arm64` package.
- Intel (`x86_64`) and downloads the `macOS-x64` package.

It verifies the package against the Release's SHA-256 checksum before copying any application files.

## 6. Complete Microsoft Device Login

During installation:

1. The official Microsoft device-login page opens.
2. The short-lived device code is copied to the macOS clipboard.
3. The installer also displays the code in a dialog.
4. Paste the code into the Microsoft page.
5. Sign in with the Microsoft account that has Business Central access.
6. Review the account and permission details shown by Microsoft and complete sign-in.

The installer waits for successful authentication before it changes Claude Desktop. The temporary device-code file is removed afterwards.

## 7. Files and Claude configuration

The application is installed under a versioned directory:

```text
~/Library/Application Support/BcMCPProxyStable/<version>/
```

Claude Desktop's configuration is located at:

```text
~/Library/Application Support/Claude/claude_desktop_config.json
```

Before modifying the file, the installer creates a timestamped backup beside it. It preserves preferences and unrelated MCP entries and adds this structure:

```json
{
  "mcpServers": {
    "bc-mcp-proxy-stable": {
      "command": "/Users/USERNAME/Library/Application Support/BcMCPProxyStable/3.2.0/BcMCPProxy",
      "args": [
        "--TenantId",
        "YOUR-TENANT-ID",
        "--ClientId",
        "YOUR-CLIENT-ID",
        "--Environment",
        "Production",
        "--Company",
        "ADVEN NEW",
        "--ServerName",
        "BcMCPProxyStable",
        "--ConfigurationName",
        "MCP BC App"
      ]
    }
  }
}
```

If ConfigurationName was empty, the last two arguments are omitted.

## 8. Verify in Claude Desktop

1. Allow the installer to restart Claude, or open Claude manually.
2. Open **Claude Desktop → Settings → Developer**.
3. Confirm that `bc-mcp-proxy-stable` is present and enabled.
4. Start a new conversation.
5. Test a simple read-only Business Central operation first.

Keep the old Python entry until the stable entry works if you selected **Keep both**.

## 9. Troubleshooting

### `Setup.command` opens in a text editor

Control-click it in Finder and choose **Open**. The ZIP published by the project preserves its executable permission, but some corporate download tools can remove it. In that case run:

```bash
cd ~/Downloads/BCMCPProxyStable-macOS-Installer
chmod +x Setup.command
./Setup.command
```

### macOS blocks the installer

Confirm that the file came from the official GitHub Release and that its checksum matches. Then use **System Settings → Privacy & Security → Open Anyway**. Do not disable Gatekeeper globally.

### Microsoft login fails

- Verify **Allow public client flows** in the Entra app registration.
- Verify that Tenant ID and Client ID are GUIDs from the same app registration.
- Verify the user's Business Central license and permissions.
- Confirm that Microsoft authentication endpoints are not blocked.

### Login succeeds but Business Central reports company not found

- Copy the company name exactly as it appears in Business Central.
- Confirm the user can open that company.
- Check the exact Environment and ConfigurationName values.
- Company names with spaces are supported by the installer.

### Claude does not show the MCP server

- Quit Claude completely and reopen it.
- Check **Settings → Developer** for the server error.
- Validate that `claude_desktop_config.json` is valid JSON.
- Confirm that the `command` file exists and is executable.

### Logs

The proxy writes a rolling log beneath the current user's local application-data directory, normally:

```text
~/.local/share/BcMCPProxyStable/Logs/proxy.log
```

Do not publish logs without reviewing them for tenant/company information.

## 10. Upgrade and rollback

To upgrade, download the latest macOS installer and run `Setup.command` again. Each version is installed in its own directory and the Claude configuration is backed up before its command path changes.

To roll back, quit Claude and restore the newest working `claude_desktop_config.json.backup-<timestamp>` file. The installer does not delete older application versions or token caches automatically.

## Using ChatGPT or Codex Desktop to assist

On the target Mac, provide the repository or tutorial link and ask:

```text
Download the latest BCMCPProxyStable macOS installer from the official
Terabit2024/BCMCPProxyStable GitHub Release. Read MACOS_INSTALLATION_TUTORIAL.md,
verify the SHA-256 checksum, back up my Claude Desktop configuration, and guide
me through the installation. Do not request or expose passwords, client secrets,
access tokens, token-cache files, or the temporary Microsoft device code.
```

You must personally review and complete Microsoft sign-in on the official Microsoft page.
