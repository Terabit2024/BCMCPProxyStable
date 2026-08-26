# Security notes

- Authentication uses delegated Microsoft Entra permissions and the operating-system protected MSAL token cache.
- Access tokens and refresh tokens are not written to application logs.
- Do not place bearer tokens, tenant-specific configuration, or generated token-cache files in a shared ZIP or Git repository.
- Prefer MSAL mode. `--CustomAuthHeader` exists for compatibility but is static and cannot refresh an expired token.
- Review Business Central tool permissions before allowing write operations from an MCP host.
