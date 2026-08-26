$ErrorActionPreference = "Stop"
$serverName = "bc-mcp-proxy-stable"
$configCandidates = @(
    (Join-Path $env:APPDATA "Claude\claude_desktop_config.json")
)
$configCandidates += Get-ChildItem (Join-Path $env:LOCALAPPDATA "Packages") -Directory -Filter "Claude_*" -ErrorAction SilentlyContinue |
    ForEach-Object { Join-Path $_.FullName "LocalCache\Roaming\Claude\claude_desktop_config.json" }
$configPath = $configCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

if ($configPath) {
    $backup = "$configPath.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -LiteralPath $configPath -Destination $backup -Force
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    if ($config.mcpServers -and $config.mcpServers.PSObject.Properties[$serverName]) {
        $config.mcpServers.PSObject.Properties.Remove($serverName)
        $config | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $configPath -Encoding UTF8
    }
}

Write-Host "Removed $serverName from Claude Desktop."
Write-Host "The application files and token cache were kept so the action is recoverable."
