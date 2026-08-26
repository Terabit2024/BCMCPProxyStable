$ErrorActionPreference = "Stop"
$configCandidates = @(
    (Join-Path $env:APPDATA "Claude\claude_desktop_config.json")
)
$configCandidates += Get-ChildItem (Join-Path $env:LOCALAPPDATA "Packages") -Directory -Filter "Claude_*" -ErrorAction SilentlyContinue |
    ForEach-Object { Join-Path $_.FullName "LocalCache\Roaming\Claude\claude_desktop_config.json" }
$configPath = $configCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $configPath) { throw "Claude Desktop configuration was not found." }

$entry = (Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json).mcpServers.'bc-mcp-proxy-stable'
if (-not $entry) { throw "bc-mcp-proxy-stable is not installed. Run Install.ps1 first." }

& $entry.command @($entry.args) --Login true
exit $LASTEXITCODE
