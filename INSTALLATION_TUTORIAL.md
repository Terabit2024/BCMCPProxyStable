# Complete Windows Installation Tutorial

This guide explains how to install **BC MCP Proxy Stable** on a new Windows computer, connect it to Microsoft Dynamics 365 Business Central, and make it available in Claude Desktop.

The graphical installer does not require Python, a preinstalled .NET runtime, or administrator rights. Microsoft authentication is completed by the user only on the official Microsoft sign-in page.

## 1. What you need

Before starting, make sure you have:

- Windows 10 or Windows 11, 64-bit.
- Claude Desktop installed and signed in.
- A Microsoft account that can access the target Business Central environment and company.
- A Microsoft Entra app registration configured as a public client application.
- The Tenant ID and Application (Client) ID for that app registration.
- The Business Central environment name and company name.
- The optional Business Central MCP `ConfigurationName`, if your setup uses one.

> Never enter a client secret, password, access token, or token-cache file into this installer. The proxy uses Device Code Flow and needs only the public Application (Client) ID.

## 2. Prepare the Microsoft Entra app registration

If your organization already uses the older Python BC MCP proxy, the same Tenant ID and Client ID can normally be reused for users in the same tenant. Each user still signs in with their own Microsoft account.

If a new app registration is required:

1. Open the [Microsoft Azure portal](https://portal.azure.com/).
2. Go to **Microsoft Entra ID → App registrations → New registration**.
3. Create a single-tenant application for your organization.
4. Open **Authentication** for the app registration.
5. Add the **Mobile and desktop applications** platform.
6. Enable this redirect URI:

   ```text
   https://login.microsoftonline.com/common/oauth2/nativeclient
   ```

7. Under advanced settings, enable **Allow public client flows**.
8. Add the delegated Dynamics 365 Business Central permissions required by your organization, normally:

   ```text
   Financials.ReadWrite.All
   user_impersonation
   ```

9. Grant administrator consent if required by your organization's policy.

Microsoft Entra changes may take several minutes to propagate.

For Microsoft's current requirements and explanation of this flow, see [Using Device Code Flow in MSAL.NET](https://learn.microsoft.com/en-us/entra/msal/dotnet/acquiring-tokens/desktop-mobile/device-code-flow).

## 3. Find the values for the installer

### Tenant ID

In the Azure portal, open:

**Microsoft Entra ID → Overview → Tenant ID**

It is a GUID in this format:

```text
11111111-2222-3333-4444-555555555555
```

### Client ID

Open:

**Microsoft Entra ID → App registrations → your BC MCP application → Overview → Application (client) ID**

It is also a GUID:

```text
aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee
```

The Client ID is not a client secret. Do not create or paste a client secret into the installer.

### Environment

Enter the Business Central environment name. The common production value is:

```text
Production
```

For a sandbox, enter its exact environment name, for example:

```text
Sandbox
```

or:

```text
SandboxUS
```

Ask your Business Central administrator if you are unsure.

### Company name

Enter the exact Business Central company name that the user can access. The name can contain spaces.

Example:

```text
CRONUS International Ltd.
```

The company name must match Business Central, including spelling and punctuation.

### ConfigurationName

This field is optional. Enter the MCP configuration name only if your Business Central MCP setup defines one.

Example:

```text
Claude MCP
```

If the older proxy configuration contains `--ConfigurationName`, reuse that value. Otherwise, leave the field empty.

## 4. Download the installer

1. Open the [latest GitHub Release](https://github.com/Terabit2024/BCMCPProxyStable/releases/latest).
2. Under **Assets**, download:

   ```text
   BCMCPProxyStable-Installer.zip
   ```

3. Extract the ZIP to a normal folder. Do not run `Setup.cmd` from inside the ZIP preview.
4. Confirm that the extracted folder contains:

   ```text
   Setup.cmd
   Install-BCMCPProxyStable.ps1
   README.md
   ```

For additional verification, download `SHA256SUMS.txt` from the same Release and compare the installer ZIP's SHA-256 checksum.

Only run the installer downloaded from the official `Terabit2024/BCMCPProxyStable` GitHub Release. If an organization blocks unsigned PowerShell scripts, ask its IT administrator to review or deploy the package.

## 5. Run the graphical installer

1. Close Claude Desktop completely.
2. Double-click `Setup.cmd`.
3. Complete the form:

| Field | What to enter | Example |
|---|---|---|
| Tenant ID | Microsoft Entra Tenant ID | `11111111-2222-3333-4444-555555555555` |
| Client ID | Application (client) ID | `aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee` |
| Environment | Exact BC environment name | `Production` |
| Company name | Exact BC company name | `CRONUS International Ltd.` |
| ConfigurationName | Optional MCP configuration | `Claude MCP` |

4. If the old Python proxy is already installed, choose whether to select:

   ```text
   Remove the old Python MCP after successful login
   ```

   Leave it unchecked if you want to test both versions side by side first. The new entry is named `bc-mcp-proxy-stable`; the historical entry is normally named `bc-mcp-proxy-advennew`.

5. Click **Install and connect to Microsoft**.

The installer then:

1. Reads the latest Release metadata from GitHub.
2. Downloads the self-contained Windows proxy package.
3. Downloads `SHA256SUMS.txt` and verifies the package before installing it.
4. Copies the application under:

   ```text
   %LOCALAPPDATA%\BcMCPProxyStable\<version>\
   ```

5. Starts Microsoft Device Code authentication.

## 6. Complete Microsoft Device Login

When authentication is required:

1. The official Microsoft device-login page opens in the default browser.
2. A short-lived device code appears in the installer window.
3. The code is copied to the Windows clipboard automatically.
4. Paste the code into the Microsoft page.
5. Sign in with the Microsoft account that has access to the selected Business Central environment and company.
6. Review the account and permission information shown by Microsoft.
7. Complete the Microsoft sign-in flow.

The installer waits for Microsoft to confirm authentication. Do not close it while sign-in is in progress.

If the browser does not open, click **Open Microsoft login** in the installer. If clipboard copy fails, click **Copy code**.

The installer never reads the Microsoft password. The device code is temporary and its handoff file is removed after login.

## 7. Claude Desktop configuration

After successful authentication, the installer:

- Locates the active Claude Desktop configuration.
- Creates a timestamped backup before changing anything.
- Preserves Claude preferences and unrelated MCP servers.
- Adds or updates `bc-mcp-proxy-stable`.
- Removes the historical Python entry only if that option was selected.
- Restarts Claude Desktop, when it can detect the installed application.

Claude Desktop commonly stores its configuration at one of these locations:

```text
%APPDATA%\Claude\claude_desktop_config.json
```

or, for the Microsoft Store version:

```text
%LOCALAPPDATA%\Packages\Claude_*\LocalCache\Roaming\Claude\claude_desktop_config.json
```

The resulting MCP entry has this structure:

```json
{
  "mcpServers": {
    "bc-mcp-proxy-stable": {
      "command": "C:\\Users\\USERNAME\\AppData\\Local\\BcMCPProxyStable\\3.1.0\\BcMCPProxy.exe",
      "args": [
        "--TenantId",
        "YOUR-TENANT-ID",
        "--ClientId",
        "YOUR-CLIENT-ID",
        "--Environment",
        "Production",
        "--Company",
        "YOUR COMPANY",
        "--ServerName",
        "BcMCPProxyStable",
        "--ConfigurationName",
        "YOUR CONFIGURATION NAME"
      ]
    }
  }
}
```

If `ConfigurationName` was left empty, those two arguments are not added.

## 8. Verify the installation in Claude

1. Wait for Claude Desktop to reopen. If it does not reopen, start it manually.
2. Open **Settings → Developer**.
3. Confirm that `bc-mcp-proxy-stable` is present and enabled.
4. Start a new Claude conversation.
5. Ask a simple, read-only Business Central question supported by your configured MCP tools.

Examples depend on the tools exposed by your Business Central MCP configuration. Begin with a read-only request before testing write operations.

Keep the old Python MCP entry until the stable entry has been tested if you did not select automatic removal.

## 9. Logs and troubleshooting

### Proxy log

```text
%LOCALAPPDATA%\BcMCPProxyStable\Logs\proxy.log
```

The log rolls automatically when it reaches its size limit.

### Claude logs

Open:

**Claude Desktop → Settings → Developer**

### `Tenant ID must be a valid GUID`

Copy the Tenant ID from Microsoft Entra **Overview**. Do not use the tenant display name or domain name.

### `Client ID must be a valid GUID`

Use the **Application (client) ID**, not the Object ID, Directory ID, or a client secret.

### Microsoft login does not start

- Confirm that **Allow public client flows** is enabled for the app registration.
- Confirm that the app registration belongs to the Tenant ID entered in the form.
- Click **Open Microsoft login** and enter the code shown in the installer.
- Check whether a corporate firewall or proxy blocks Microsoft authentication endpoints.

### Microsoft login succeeds but Business Central access fails

- Verify the user's Business Central license and permissions.
- Verify the exact environment and company names.
- Verify that the required delegated API permissions and administrator consent are configured.
- Verify `ConfigurationName`, or leave it empty if the Business Central MCP setup does not use one.

### Claude does not restart

The installation may still be complete. Close all Claude processes and open Claude Desktop manually.

### Installer cannot download the package

- Confirm access to `github.com` and `api.github.com`.
- Confirm that a corporate proxy is not blocking GitHub Release downloads.
- Download the full `BCMCPProxyStable-<version>-Windows-x64.zip` asset and follow the manual installation instructions if required.

### Force authentication again

Run `Login.ps1` from the installed version folder:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
& "$env:LOCALAPPDATA\BcMCPProxyStable\3.1.0\Login.ps1"
```

## 10. Upgrade or uninstall

### Upgrade

Download the latest `BCMCPProxyStable-Installer.zip` and run `Setup.cmd` again. The installer downloads the current Release, installs it into its versioned folder, backs up the Claude configuration, and updates the MCP command path.

### Uninstall from Claude

Close Claude Desktop and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
& "$env:LOCALAPPDATA\BcMCPProxyStable\3.1.0\Uninstall.ps1"
```

The uninstall script removes the `bc-mcp-proxy-stable` entry from Claude after making a backup. Application files and the token cache are kept so the action remains recoverable.

## Security summary

- Download only from the official public Release.
- Verify SHA-256 checksums when distributing the ZIP internally.
- Do not distribute another user's Claude configuration, token cache, or logs.
- Tenant ID and Client ID identify the tenant and public application; they are not passwords.
- Never enter a client secret into the installer.
- Enter Microsoft credentials only on the official Microsoft sign-in page.
- Every Windows user completes their own Microsoft login and receives their own cached token.
