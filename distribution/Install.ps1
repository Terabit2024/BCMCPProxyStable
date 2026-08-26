[CmdletBinding()]
param(
    [string]$TenantId,
    [string]$ClientId,
    [string]$Environment = "Production",
    [string]$Company,
    [string]$ConfigurationName = "",
    [switch]$SkipLogin
)

$ErrorActionPreference = "Stop"
$serverName = "bc-mcp-proxy-stable"
$version = "3.1.0"
$packageRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceApp = Join-Path $packageRoot "app"
$installRoot = Join-Path $env:LOCALAPPDATA "BcMCPProxyStable\$version"
$executable = Join-Path $installRoot "BcMCPProxy.exe"

function Read-Required([string]$label, [string]$value) {
    while ([string]::IsNullOrWhiteSpace($value)) {
        $value = Read-Host $label
    }
    return $value.Trim()
}

function Find-ClaudeConfig {
    $classic = Join-Path $env:APPDATA "Claude\claude_desktop_config.json"
    if (Test-Path -LiteralPath $classic) { return $classic }

    $packageRoot = Join-Path $env:LOCALAPPDATA "Packages"
    $candidate = Get-ChildItem -LiteralPath $packageRoot -Directory -Filter "Claude_*" -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName "LocalCache\Roaming\Claude\claude_desktop_config.json" } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
    if ($candidate) { return $candidate }

    $directory = Split-Path -Parent $classic
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    return $classic
}

$TenantId = Read-Required "Microsoft Entra Tenant ID" $TenantId
$ClientId = Read-Required "Microsoft Entra Application (Client) ID" $ClientId
$Environment = Read-Required "Business Central environment" $Environment
$Company = Read-Required "Business Central company" $Company
if (-not $PSBoundParameters.ContainsKey("ConfigurationName")) {
    $ConfigurationName = Read-Host "MCP ConfigurationName (optional)"
}

if (-not (Test-Path -LiteralPath (Join-Path $sourceApp "BcMCPProxy.exe"))) {
    throw "Package is incomplete: app\BcMCPProxy.exe was not found."
}

New-Item -ItemType Directory -Path $installRoot -Force | Out-Null
Copy-Item -Path (Join-Path $sourceApp "*") -Destination $installRoot -Recurse -Force

$serverArgs = @(
    "--TenantId", $TenantId,
    "--ClientId", $ClientId,
    "--Environment", $Environment,
    "--Company", $Company,
    "--ServerName", "BcMCPProxyStable"
)
if (-not [string]::IsNullOrWhiteSpace($ConfigurationName)) {
    $serverArgs += @("--ConfigurationName", $ConfigurationName)
}

if (-not $SkipLogin) {
    Write-Host "Starting Microsoft login. The browser will open and the device code is copied to clipboard." -ForegroundColor Cyan
    & $executable @serverArgs --Login true
    if ($LASTEXITCODE -ne 0) { throw "Authentication failed with exit code $LASTEXITCODE." }
}

$configPath = Find-ClaudeConfig
$configDirectory = Split-Path -Parent $configPath
New-Item -ItemType Directory -Path $configDirectory -Force | Out-Null

if (Test-Path -LiteralPath $configPath) {
    $backup = "$configPath.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -LiteralPath $configPath -Destination $backup -Force
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
} else {
    $config = [pscustomobject]@{}
}

if ($null -eq $config.mcpServers) {
    $config | Add-Member -NotePropertyName mcpServers -NotePropertyValue ([pscustomobject]@{})
}

$entry = [pscustomobject]@{
    command = $executable
    args = $serverArgs
}

$existing = $config.mcpServers.PSObject.Properties[$serverName]
if ($null -ne $existing) {
    $existing.Value = $entry
} else {
    $config.mcpServers | Add-Member -NotePropertyName $serverName -NotePropertyValue $entry
}

$config | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $configPath -Encoding UTF8

Write-Host "Installed $serverName version $version." -ForegroundColor Green
Write-Host "Claude config: $configPath"
Write-Host "Close Claude completely if it is running, then start it again."
