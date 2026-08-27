# Changelog

## 3.2.0 - 2026-08-26

- Added self-contained macOS packages for Apple Silicon (`arm64`) and Intel (`x64`).
- Added a guided `Setup.command` installer that selects the correct architecture, verifies SHA-256, and requires no Python or separately installed .NET runtime.
- Added native macOS dialogs for configuration values and Microsoft Device Login.
- Added safe backup/merge of `~/Library/Application Support/Claude/claude_desktop_config.json` while preserving unrelated MCP servers.
- Added Claude Desktop restart, rollback guidance, Gatekeeper guidance, and a complete English macOS tutorial.
- Prevented Claude's background MCP process from opening Microsoft Device Login automatically; interactive authentication now runs only through the installer or explicit `--Login true` mode.
- Fixed multi-account token-cache selection by trying every cached Microsoft account instead of relying on unspecified first-account ordering.
- Serialized token acquisition inside each proxy process to avoid duplicate refresh/login attempts.
- Removed temporary device codes from application log messages.
- Added a clear recovery error directing users to the installer when interactive consent or sign-in is genuinely required.
- Switched the default delegated token scope from `.default` to the documented Business Central `user_impersonation` scope so unrelated or newly added static permissions do not trigger recurring consent errors during refresh.

## 3.1.0 - 2026-08-26

- Added a no-admin Windows GUI bootstrap installer that downloads and verifies the latest release package.
- Added form fields for tenant, client, environment, company, and optional configuration name.
- Added a temporary device-code handoff so the installer can show and copy the Microsoft device code while the official sign-in page is open.
- Added safe Claude configuration backup/merge and automatic Claude Desktop restart.
- Preserved existing MCP server entries by default, with an explicit option to remove the historical Python entry after successful authentication.

## 3.0.0 - 2026-08-26

- Upgraded the MCP C# SDK from `0.4.0-preview.3` to stable `1.4.1`.
- Added SSE reconnection with configurable retry count and delay.
- Added automatic upstream session recreation and one safe retry after transport, 401, 404, timeout, and transient 5xx failures.
- Removed the global 30-second `HttpClient` timeout and added per-tool timeouts.
- Added HTTP/2 keep-alive pings and bounded connection pooling.
- Added a separate `--Login true` flow so interactive authentication happens before Claude starts the server.
- Switched the default endpoint to `https://mcp.businesscentral.dynamics.com` and added the current required headers.
- Preserved the historical endpoint through `--UseLegacyEndpoint true`.
- Added automatic MCP header encoding for non-ASCII company and configuration names.
- Added rolling file logs under `%LOCALAPPDATA%\BcMCPProxyStable\Logs` while keeping stdout clean for JSON-RPC.
- Added a self-contained Windows distribution and installer.
