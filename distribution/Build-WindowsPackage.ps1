[CmdletBinding()]
param(
    [string]$Version = "3.1.0",
    [string]$OutputDirectory = (Join-Path (Split-Path -Parent $PSScriptRoot) "artifacts")
)

$ErrorActionPreference = "Stop"
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$publishDirectory = Join-Path $repositoryRoot "publish\win-x64"
$packageDirectory = Join-Path $repositoryRoot "artifacts\package"
$packageName = "BCMCPProxyStable-$Version-Windows-x64.zip"
$packagePath = Join-Path $OutputDirectory $packageName
$installerPath = Join-Path $OutputDirectory "BCMCPProxyStable-Installer.zip"

dotnet publish (Join-Path $repositoryRoot "BcMCPProxy.csproj") `
    -c Release -r win-x64 --self-contained true `
    -p:PublishSingleFile=true -p:DebugType=None -p:DebugSymbols=false `
    -o $publishDirectory
if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed with exit code $LASTEXITCODE." }

if (Test-Path -LiteralPath $packageDirectory) {
    Remove-Item -LiteralPath $packageDirectory -Recurse -Force
}
New-Item -ItemType Directory -Path (Join-Path $packageDirectory "app") -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $publishDirectory "BcMCPProxy.exe") -Destination (Join-Path $packageDirectory "app\BcMCPProxy.exe")
Copy-Item -LiteralPath (Join-Path $repositoryRoot "CHANGELOG.md") -Destination $packageDirectory
Copy-Item -LiteralPath (Join-Path $repositoryRoot "SECURITY.md") -Destination $packageDirectory
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "Install.ps1") -Destination $packageDirectory
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "Login.ps1") -Destination $packageDirectory
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "Uninstall.ps1") -Destination $packageDirectory
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "README_AL.md") -Destination $packageDirectory

New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
Remove-Item -LiteralPath $packagePath -Force -ErrorAction SilentlyContinue
Compress-Archive -Path (Join-Path $packageDirectory "*") -DestinationPath $packagePath -CompressionLevel Optimal

Remove-Item -LiteralPath $installerPath -Force -ErrorAction SilentlyContinue
Compress-Archive -Path (Join-Path $repositoryRoot "installer\*") -DestinationPath $installerPath -CompressionLevel Optimal

$checksumPath = Join-Path $OutputDirectory "SHA256SUMS.txt"
$lines = @()
foreach ($path in @($packagePath, $installerPath)) {
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    $lines += "$hash  $(Split-Path -Leaf $path)"
}
[System.IO.File]::WriteAllLines($checksumPath, $lines, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "Created $packagePath"
Write-Host "Created $installerPath"
Write-Host "Created $checksumPath"

