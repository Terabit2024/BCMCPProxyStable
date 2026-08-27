# Business Central MCP Proxy Stable 3.2.0

Ky version lidh Claude Desktop me Business Central MCP përmes `stdio` dhe endpoint-it zyrtar Streamable HTTP.

## Përmirësimet kryesore

- Nuk kërkon Python ose .NET të instaluar; paketa Windows është self-contained.
- Rilidh automatikisht SSE stream-in pas ndërprerjes së rrjetit.
- Krijon sesion të ri pas skadimit të sesionit, `401`, `404` ose gabimeve të përkohshme të serverit.
- Rifreskon token-in për çdo kërkesë përmes MSAL.
- Bën login para nisjes së Claude, në mënyrë që Claude të mos presë mbi 60 sekonda gjatë inicializimit.
- Mban log-et te `%LOCALAPPDATA%\BcMCPProxyStable\Logs\proxy.log`; `stdout` mbetet vetëm për MCP JSON-RPC.

## Instalimi

### Instalimi automatik me forme grafike

1. Te GitHub Releases shkarko `BCMCPProxyStable-Installer.zip`.
2. Nxirre ZIP-in dhe hape `Setup.cmd` me double-click.
3. Ploteso Tenant ID, Client ID, environment, company dhe optional ConfigurationName.
4. Instaluesi shkarkon paketen e fundit, e verifikon me SHA-256 dhe hap Microsoft Device Login.
5. Kodi shfaqet ne forme dhe kopjohet ne clipboard. Perfundoni login-in vetem ne faqen zyrtare Microsoft.
6. Pas login-it, konfigurimi ruhet me backup dhe Claude Desktop riniset automatikisht.

Nuk kerkohet Python, .NET i instaluar ose administrator. Instaluesi nuk lexon dhe nuk ruan password-in.

### Instalimi manual nga paketa e plote

1. Nxirre ZIP-in në një folder normal.
2. Mbylle plotësisht Claude Desktop.
3. Hap PowerShell në folderin e paketës.
4. Ekzekuto:

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass
   .\Install.ps1
   ```

5. Jep Tenant ID, Client ID, environment, company dhe optional ConfigurationName.
6. Browser-i hapet për Microsoft login. Kodi kopjohet automatikisht në clipboard.
7. Hape përsëri Claude Desktop dhe aktivizo serverin `bc-mcp-proxy-stable`.

Instaluesi krijon backup të `claude_desktop_config.json` dhe nuk fshin serverët ekzistues.

## Shpërndarja te një person tjetër

Dërgo vetëm ZIP-in e paketës. Mos dërgo konfigurimin tënd të Claude, token cache-in ose log-et. Personi tjetër ekzekuton `Install.ps1` dhe përdor tenant/client/company të vetat.

## Çinstalimi

Mbylle Claude Desktop dhe ekzekuto:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\Uninstall.ps1
```

## Diagnostikimi

- Log i proxy-së: `%LOCALAPPDATA%\BcMCPProxyStable\Logs\proxy.log`
- Log-et e Claude: `Settings > Developer`
- Nëse login-i duhet përsëritur, ekzekuto përsëri `Install.ps1` ose `Login.ps1`.
