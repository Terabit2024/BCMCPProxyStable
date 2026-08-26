$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$installerPath = Join-Path $repositoryRoot "installer\Install-BCMCPProxyStable.ps1"
$installerSource = Get-Content -LiteralPath $installerPath -Raw
$formMarker = '$form = New-Object System.Windows.Forms.Form'
$formIndex = $installerSource.IndexOf($formMarker)
if ($formIndex -lt 0) { throw "Could not isolate installer functions." }

# Load only functions and constants; never display the GUI during tests.
Invoke-Expression $installerSource.Substring(0, $formIndex)

function Set-InstallerStatus { param([string]$Message, $Color) }

$testRoot = Join-Path $repositoryRoot "artifacts\installer-tests"
$testConfig = Join-Path $testRoot "claude_desktop_config.json"
if (Test-Path -LiteralPath $testRoot) {
    Remove-Item -LiteralPath $testRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null

try {
    $initial = [pscustomobject][ordered]@{
        preferences = [pscustomobject]@{ keepAwakeEnabled = $true }
        mcpServers = [pscustomobject][ordered]@{
            "another-server" = [pscustomobject]@{ command = "other.exe"; args = @() }
            "bc-mcp-proxy-advennew" = [pscustomobject]@{ command = "python.exe"; args = @("-m", "bc_mcp_proxy") }
        }
    }
    [IO.File]::WriteAllText($testConfig, ($initial | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding($false)))

    $arguments = Get-ServerArguments `
        -TenantId "11111111-1111-1111-1111-111111111111" `
        -ClientId "22222222-2222-2222-2222-222222222222" `
        -EnvironmentName "Production" `
        -Company "ADVEN NEW" `
        -ConfigurationName "MCP BC App"

    $result = Update-ClaudeConfig `
        -Executable "C:\Tools\BcMCPProxy.exe" `
        -ServerArguments $arguments `
        -RemoveOldServer $false `
        -ConfigPath $testConfig

    $merged = Get-Content -LiteralPath $testConfig -Raw | ConvertFrom-Json
    if (-not $merged.preferences.keepAwakeEnabled) { throw "Preferences were not preserved." }
    if (-not $merged.mcpServers.'another-server') { throw "Unrelated MCP server was not preserved." }
    if (-not $merged.mcpServers.'bc-mcp-proxy-advennew') { throw "Old server should have been preserved by default." }
    if (-not $merged.mcpServers.'bc-mcp-proxy-stable') { throw "Stable server was not added." }
    if (-not (Test-Path -LiteralPath $result.BackupPath)) { throw "Configuration backup was not created." }

    $null = Update-ClaudeConfig `
        -Executable "C:\Tools\BcMCPProxy.exe" `
        -ServerArguments $arguments `
        -RemoveOldServer $true `
        -ConfigPath $testConfig
    $withoutOld = Get-Content -LiteralPath $testConfig -Raw | ConvertFrom-Json
    if ($withoutOld.mcpServers.'bc-mcp-proxy-advennew') { throw "Old Python server was not removed when explicitly requested." }
    if (-not $withoutOld.mcpServers.'another-server') { throw "Unrelated MCP server was removed." }

    Write-Host "Installer configuration tests passed."
}
finally {
    if (Test-Path -LiteralPath $testRoot) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
