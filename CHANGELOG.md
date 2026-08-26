# Changelog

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
