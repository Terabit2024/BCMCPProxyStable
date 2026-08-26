#requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$script:Repository = "Terabit2024/BCMCPProxyStable"
$script:ReleaseApi = "https://api.github.com/repos/$($script:Repository)/releases/latest"
$script:ServerName = "bc-mcp-proxy-stable"
$script:OldServerName = "bc-mcp-proxy-advennew"
$script:TempRoot = $null
$script:DeviceUrl = "https://microsoft.com/devicelogin"

function Set-InstallerStatus {
    param([string]$Message, [System.Drawing.Color]$Color = [System.Drawing.Color]::FromArgb(45, 55, 72))
    $statusLabel.Text = $Message
    $statusLabel.ForeColor = $Color
    [System.Windows.Forms.Application]::DoEvents()
}

function Add-LabeledTextBox {
    param(
        [string]$Label,
        [int]$Top,
        [string]$DefaultValue = "",
        [bool]$Optional = $false
    )

    $labelControl = New-Object System.Windows.Forms.Label
    $labelControl.Location = New-Object System.Drawing.Point(28, $Top)
    $labelControl.Size = New-Object System.Drawing.Size(190, 22)
    $labelControl.Text = if ($Optional) { "$Label (optional)" } else { $Label }
    $form.Controls.Add($labelControl)

    $textBox = New-Object System.Windows.Forms.TextBox
    $textBox.Location = New-Object System.Drawing.Point(220, ($Top - 2))
    $textBox.Size = New-Object System.Drawing.Size(355, 25)
    $textBox.Text = $DefaultValue
    $form.Controls.Add($textBox)
    return $textBox
}

function Get-ReleasePackage {
    param([string]$Destination)

    Set-InstallerStatus "Duke lexuar versionin e fundit nga GitHub..."
    $headers = @{ "User-Agent" = "BCMCPProxyStable-GUI-Installer" }
    $release = Invoke-RestMethod -Uri $script:ReleaseApi -Headers $headers -UseBasicParsing
    $packageAsset = $release.assets | Where-Object { $_.name -match '^BCMCPProxyStable-[0-9.]+-Windows-x64\.zip$' } | Select-Object -First 1
    $checksumAsset = $release.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1

    if (-not $packageAsset) {
        throw "GitHub Release nuk permban paketen Windows x64."
    }
    if (-not $checksumAsset) {
        throw "GitHub Release nuk permban SHA256SUMS.txt; shkarkimi nuk do te vazhdoje pa verifikim."
    }

    $zipPath = Join-Path $Destination $packageAsset.name
    $checksumPath = Join-Path $Destination "SHA256SUMS.txt"
    Set-InstallerStatus "Duke shkarkuar $($packageAsset.name)..."
    Invoke-WebRequest -Uri $packageAsset.browser_download_url -Headers $headers -UseBasicParsing -OutFile $zipPath
    Invoke-WebRequest -Uri $checksumAsset.browser_download_url -Headers $headers -UseBasicParsing -OutFile $checksumPath

    Set-InstallerStatus "Duke verifikuar integritetin e paketes..."
    $checksumText = Get-Content -LiteralPath $checksumPath -Raw
    $escapedName = [Regex]::Escape($packageAsset.name)
    $match = [Regex]::Match($checksumText, "(?im)^([a-f0-9]{64})\s+\*?$escapedName\s*$")
    if (-not $match.Success) {
        throw "Nuk u gjet checksum-i per $($packageAsset.name)."
    }

    $expectedHash = $match.Groups[1].Value.ToLowerInvariant()
    $actualHash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $expectedHash) {
        throw "Verifikimi SHA-256 deshtoi. Paketa nuk do te instalohet."
    }

    return [pscustomobject]@{
        ZipPath = $zipPath
        Version = ([string]$release.tag_name).TrimStart('v')
        AssetName = $packageAsset.name
    }
}

function Install-ReleasePackage {
    param($ReleasePackage, [string]$WorkingDirectory)

    $stagingPath = Join-Path $WorkingDirectory "package"
    New-Item -ItemType Directory -Path $stagingPath -Force | Out-Null
    Set-InstallerStatus "Duke nxjerre paketen e verifikuar..."
    [System.IO.Compression.ZipFile]::ExtractToDirectory($ReleasePackage.ZipPath, $stagingPath)

    $sourceExecutable = Join-Path $stagingPath "app\BcMCPProxy.exe"
    if (-not (Test-Path -LiteralPath $sourceExecutable)) {
        throw "Paketa eshte e paplote: app\BcMCPProxy.exe mungon."
    }

    $installRoot = Join-Path $env:LOCALAPPDATA "BcMCPProxyStable\$($ReleasePackage.Version)"
    New-Item -ItemType Directory -Path $installRoot -Force | Out-Null
    Copy-Item -Path (Join-Path $stagingPath "app\*") -Destination $installRoot -Recurse -Force
    Get-ChildItem -LiteralPath $stagingPath -File | Copy-Item -Destination $installRoot -Force

    return [pscustomobject]@{
        InstallRoot = $installRoot
        Executable = (Join-Path $installRoot "BcMCPProxy.exe")
    }
}

function Get-ServerArguments {
    param(
        [string]$TenantId,
        [string]$ClientId,
        [string]$EnvironmentName,
        [string]$Company,
        [string]$ConfigurationName
    )

    $arguments = @(
        "--TenantId", $TenantId,
        "--ClientId", $ClientId,
        "--Environment", $EnvironmentName,
        "--Company", $Company,
        "--ServerName", "BcMCPProxyStable"
    )
    if (-not [string]::IsNullOrWhiteSpace($ConfigurationName)) {
        $arguments += @("--ConfigurationName", $ConfigurationName.Trim())
    }
    return ,$arguments
}

function ConvertTo-ProcessArgumentString {
    param([string[]]$Arguments)
    return (($Arguments | ForEach-Object { '"' + ($_.Replace('"', '\"')) + '"' }) -join ' ')
}

function Invoke-DeviceLogin {
    param([string]$Executable, [string[]]$ServerArguments, [string]$WorkingDirectory)

    $deviceCodePath = Join-Path $WorkingDirectory "device-code.json"
    $loginArguments = @($ServerArguments) + @(
        "--DeviceCodeOutputFile", $deviceCodePath,
        "--Login", "true"
    )

    $deviceCodeBox.Text = "Duke pritur kodin..."
    $copyCodeButton.Enabled = $false
    Set-InstallerStatus "Microsoft login po fillon. Prisni hapjen e browser-it..."

    $process = Start-Process -FilePath $Executable `
        -ArgumentList (ConvertTo-ProcessArgumentString $loginArguments) `
        -WindowStyle Hidden -PassThru

    $deadline = [DateTime]::UtcNow.AddMinutes(15)
    $deviceCodeLoaded = $false
    while (-not $process.HasExited) {
        if (-not $deviceCodeLoaded -and (Test-Path -LiteralPath $deviceCodePath)) {
            try {
                $device = Get-Content -LiteralPath $deviceCodePath -Raw | ConvertFrom-Json
                if ($device.userCode) {
                    $deviceCodeBox.Text = [string]$device.userCode
                    $script:DeviceUrl = [string]$device.verificationUrl
                    $copyCodeButton.Enabled = $true
                    $deviceCodeLoaded = $true
                    try {
                        [System.Windows.Forms.Clipboard]::SetText([string]$device.userCode)
                        Set-InstallerStatus "Kodi u kopjua. Vendoseni ne faqen Microsoft dhe perfundoni login-in." ([System.Drawing.Color]::FromArgb(30, 110, 65))
                    }
                    catch {
                        Set-InstallerStatus "Kodi u shfaq. Klikoni Kopjo kodin dhe perfundoni login-in ne Microsoft." ([System.Drawing.Color]::FromArgb(160, 95, 0))
                    }
                }
            }
            catch {
                # The proxy may still be finishing the small JSON file; retry on the next tick.
            }
        }

        if ([DateTime]::UtcNow -ge $deadline) {
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            throw "Microsoft login nuk perfundoi brenda 15 minutave."
        }

        [System.Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 200
        $process.Refresh()
    }

    $process.WaitForExit()
    if ($process.ExitCode -ne 0) {
        $logPath = Join-Path $env:LOCALAPPDATA "BcMCPProxyStable\Logs\proxy.log"
        throw "Microsoft login deshtoi (exit code $($process.ExitCode)). Kontrolloni log-un: $logPath"
    }

    Remove-Item -LiteralPath $deviceCodePath -Force -ErrorAction SilentlyContinue
    Set-InstallerStatus "Microsoft login perfundoi me sukses." ([System.Drawing.Color]::FromArgb(30, 110, 65))
}

function Find-ClaudeConfig {
    $classic = Join-Path $env:APPDATA "Claude\claude_desktop_config.json"
    if (Test-Path -LiteralPath $classic) { return $classic }

    $packagesRoot = Join-Path $env:LOCALAPPDATA "Packages"
    $packageDirectory = Get-ChildItem -LiteralPath $packagesRoot -Directory -Filter "Claude_*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($packageDirectory) {
        return (Join-Path $packageDirectory.FullName "LocalCache\Roaming\Claude\claude_desktop_config.json")
    }

    return $classic
}

function Update-ClaudeConfig {
    param(
        [string]$Executable,
        [string[]]$ServerArguments,
        [bool]$RemoveOldServer,
        [string]$ConfigPath
    )

    Set-InstallerStatus "Duke bere backup dhe perditesuar Claude config..."
    if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
        $ConfigPath = Find-ClaudeConfig
    }
    $configDirectory = Split-Path -Parent $ConfigPath
    New-Item -ItemType Directory -Path $configDirectory -Force | Out-Null

    if (Test-Path -LiteralPath $ConfigPath) {
        $backupPath = "$ConfigPath.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $ConfigPath -Destination $backupPath -Force
        $config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
    }
    else {
        $config = [pscustomobject]@{}
        $backupPath = $null
    }

    if ($null -eq $config.mcpServers) {
        $config | Add-Member -NotePropertyName mcpServers -NotePropertyValue ([pscustomobject]@{})
    }

    $entry = [pscustomobject][ordered]@{
        command = $Executable
        args = $ServerArguments
    }

    if ($config.mcpServers.PSObject.Properties[$script:ServerName]) {
        $config.mcpServers.PSObject.Properties.Remove($script:ServerName)
    }
    $config.mcpServers | Add-Member -NotePropertyName $script:ServerName -NotePropertyValue $entry

    if ($RemoveOldServer -and $config.mcpServers.PSObject.Properties[$script:OldServerName]) {
        $config.mcpServers.PSObject.Properties.Remove($script:OldServerName)
    }

    $json = $config | ConvertTo-Json -Depth 50
    [System.IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding($false)))

    return [pscustomobject]@{
        ConfigPath = $ConfigPath
        BackupPath = $backupPath
    }
}

function Restart-ClaudeDesktop {
    $processes = @(Get-Process -Name "Claude" -ErrorAction SilentlyContinue)
    $existingPath = $null
    foreach ($process in $processes) {
        try {
            if ($process.Path) { $existingPath = $process.Path; break }
        }
        catch { }
    }

    if ($processes.Count -gt 0) {
        Set-InstallerStatus "Duke mbyllur Claude Desktop..."
        $processes | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }

    Set-InstallerStatus "Duke hapur Claude Desktop..."
    if ($existingPath -and (Test-Path -LiteralPath $existingPath)) {
        try {
            Start-Process -FilePath $existingPath | Out-Null
            return $true
        }
        catch { }
    }

    $knownPaths = @(
        (Join-Path $env:LOCALAPPDATA "Programs\Claude\Claude.exe"),
        (Join-Path $env:LOCALAPPDATA "AnthropicClaude\Claude.exe"),
        (Join-Path $env:LOCALAPPDATA "Claude\Claude.exe")
    )
    foreach ($knownPath in $knownPaths) {
        if (Test-Path -LiteralPath $knownPath) {
            try {
                Start-Process -FilePath $knownPath | Out-Null
                return $true
            }
            catch { }
        }
    }

    try {
        $package = Get-AppxPackage | Where-Object {
            $_.PackageFamilyName -like "Claude_*" -or $_.Name -like "*Claude*"
        } | Select-Object -First 1
        if ($package) {
            $manifest = Get-AppxPackageManifest -Package $package.PackageFullName
            $application = @($manifest.Package.Applications.Application) | Select-Object -First 1
            $shellTarget = "shell:AppsFolder\$($package.PackageFamilyName)!$($application.Id)"
            Start-Process -FilePath "explorer.exe" -ArgumentList $shellTarget | Out-Null
            return $true
        }
    }
    catch { }

    return $false
}

function Test-GuidField {
    param([string]$Value)
    $parsed = [Guid]::Empty
    return [Guid]::TryParse($Value, [ref]$parsed)
}

$form = New-Object System.Windows.Forms.Form
$form.Text = "Business Central MCP Proxy Stable - Installer"
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(630, 620)
$form.MinimumSize = New-Object System.Drawing.Size(630, 620)
$form.MaximizeBox = $false
$form.FormBorderStyle = "FixedDialog"
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$form.BackColor = [System.Drawing.Color]::White

$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Location = New-Object System.Drawing.Point(28, 22)
$titleLabel.Size = New-Object System.Drawing.Size(555, 34)
$titleLabel.Font = New-Object System.Drawing.Font("Segoe UI Semibold", 17)
$titleLabel.Text = "Business Central MCP Proxy Stable"
$form.Controls.Add($titleLabel)

$subtitleLabel = New-Object System.Windows.Forms.Label
$subtitleLabel.Location = New-Object System.Drawing.Point(30, 60)
$subtitleLabel.Size = New-Object System.Drawing.Size(550, 42)
$subtitleLabel.Text = "Shkarkon versionin e verifikuar, kryen Microsoft Device Login, perditeson Claude dhe e rinis automatikisht. Nuk kerkon Python ose .NET."
$form.Controls.Add($subtitleLabel)

$tenantBox = Add-LabeledTextBox "Tenant ID" 120
$clientBox = Add-LabeledTextBox "Client ID" 160
$environmentBox = Add-LabeledTextBox "Environment" 200 "Production"
$companyBox = Add-LabeledTextBox "Company name" 240
$configurationBox = Add-LabeledTextBox "ConfigurationName" 280 "" $true

$removeOldCheckBox = New-Object System.Windows.Forms.CheckBox
$removeOldCheckBox.Location = New-Object System.Drawing.Point(220, 318)
$removeOldCheckBox.Size = New-Object System.Drawing.Size(355, 25)
$removeOldCheckBox.Text = "Hiq MCP-ne e vjeter Python pas login-it te suksesshem"
$removeOldCheckBox.Checked = $false
$form.Controls.Add($removeOldCheckBox)

$deviceGroup = New-Object System.Windows.Forms.GroupBox
$deviceGroup.Location = New-Object System.Drawing.Point(28, 358)
$deviceGroup.Size = New-Object System.Drawing.Size(547, 92)
$deviceGroup.Text = "Microsoft Device Login"
$form.Controls.Add($deviceGroup)

$deviceCodeBox = New-Object System.Windows.Forms.TextBox
$deviceCodeBox.Location = New-Object System.Drawing.Point(18, 34)
$deviceCodeBox.Size = New-Object System.Drawing.Size(185, 30)
$deviceCodeBox.Font = New-Object System.Drawing.Font("Consolas", 14, [System.Drawing.FontStyle]::Bold)
$deviceCodeBox.ReadOnly = $true
$deviceCodeBox.TextAlign = "Center"
$deviceCodeBox.Text = "Kodi shfaqet ketu"
$deviceGroup.Controls.Add($deviceCodeBox)

$copyCodeButton = New-Object System.Windows.Forms.Button
$copyCodeButton.Location = New-Object System.Drawing.Point(215, 32)
$copyCodeButton.Size = New-Object System.Drawing.Size(115, 32)
$copyCodeButton.Text = "Kopjo kodin"
$copyCodeButton.Enabled = $false
$copyCodeButton.Add_Click({
    if (-not [string]::IsNullOrWhiteSpace($deviceCodeBox.Text)) {
        [System.Windows.Forms.Clipboard]::SetText($deviceCodeBox.Text)
    }
})
$deviceGroup.Controls.Add($copyCodeButton)

$openLoginButton = New-Object System.Windows.Forms.Button
$openLoginButton.Location = New-Object System.Drawing.Point(342, 32)
$openLoginButton.Size = New-Object System.Drawing.Size(185, 32)
$openLoginButton.Text = "Hap Microsoft login"
$openLoginButton.Add_Click({ Start-Process $script:DeviceUrl })
$deviceGroup.Controls.Add($openLoginButton)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Location = New-Object System.Drawing.Point(30, 468)
$statusLabel.Size = New-Object System.Drawing.Size(545, 42)
$statusLabel.Text = "Gati per instalim."
$form.Controls.Add($statusLabel)

$installButton = New-Object System.Windows.Forms.Button
$installButton.Location = New-Object System.Drawing.Point(315, 522)
$installButton.Size = New-Object System.Drawing.Size(260, 42)
$installButton.Text = "Instalo dhe lidhu me Microsoft"
$installButton.BackColor = [System.Drawing.Color]::FromArgb(37, 99, 235)
$installButton.ForeColor = [System.Drawing.Color]::White
$installButton.FlatStyle = "Flat"
$installButton.Add_Click({
    if (-not (Test-GuidField $tenantBox.Text.Trim())) {
        [System.Windows.Forms.MessageBox]::Show("Tenant ID duhet te jete GUID valid.", "Te dhena jo valide", "OK", "Warning") | Out-Null
        $tenantBox.Focus()
        return
    }
    if (-not (Test-GuidField $clientBox.Text.Trim())) {
        [System.Windows.Forms.MessageBox]::Show("Client ID duhet te jete GUID valid.", "Te dhena jo valide", "OK", "Warning") | Out-Null
        $clientBox.Focus()
        return
    }
    if ([string]::IsNullOrWhiteSpace($environmentBox.Text) -or [string]::IsNullOrWhiteSpace($companyBox.Text)) {
        [System.Windows.Forms.MessageBox]::Show("Environment dhe Company name jane te detyrueshme.", "Te dhena jo valide", "OK", "Warning") | Out-Null
        return
    }

    $installButton.Enabled = $false
    $form.UseWaitCursor = $true
    try {
        $script:TempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("BcMCPProxyStable-Installer-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $script:TempRoot -Force | Out-Null

        $releasePackage = Get-ReleasePackage -Destination $script:TempRoot
        $installed = Install-ReleasePackage -ReleasePackage $releasePackage -WorkingDirectory $script:TempRoot
        $serverArguments = Get-ServerArguments `
            -TenantId $tenantBox.Text.Trim() `
            -ClientId $clientBox.Text.Trim() `
            -EnvironmentName $environmentBox.Text.Trim() `
            -Company $companyBox.Text.Trim() `
            -ConfigurationName $configurationBox.Text.Trim()

        Invoke-DeviceLogin -Executable $installed.Executable -ServerArguments $serverArguments -WorkingDirectory $script:TempRoot
        $configResult = Update-ClaudeConfig `
            -Executable $installed.Executable `
            -ServerArguments $serverArguments `
            -RemoveOldServer $removeOldCheckBox.Checked

        $claudeStarted = Restart-ClaudeDesktop
        $form.UseWaitCursor = $false
        if ($claudeStarted) {
            Set-InstallerStatus "Instalimi perfundoi. Claude Desktop u rinis." ([System.Drawing.Color]::FromArgb(30, 110, 65))
        }
        else {
            Set-InstallerStatus "Instalimi perfundoi. Hapeni Claude Desktop manualisht." ([System.Drawing.Color]::FromArgb(160, 95, 0))
        }

        $backupMessage = if ($configResult.BackupPath) { "`nBackup: $($configResult.BackupPath)" } else { "" }
        [System.Windows.Forms.MessageBox]::Show(
            "BC MCP Proxy Stable u instalua dhe Microsoft login perfundoi me sukses.`n`nClaude config: $($configResult.ConfigPath)$backupMessage",
            "Instalimi perfundoi",
            "OK",
            "Information") | Out-Null
    }
    catch {
        $form.UseWaitCursor = $false
        Set-InstallerStatus "Instalimi deshtoi. Asnje password ose token nuk u ruajt." ([System.Drawing.Color]::FromArgb(180, 35, 35))
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "Gabim gjate instalimit", "OK", "Error") | Out-Null
    }
    finally {
        $installButton.Enabled = $true
        $form.UseWaitCursor = $false
        if ($script:TempRoot -and (Test-Path -LiteralPath $script:TempRoot)) {
            Remove-Item -LiteralPath $script:TempRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
})
$form.Controls.Add($installButton)

$cancelButton = New-Object System.Windows.Forms.Button
$cancelButton.Location = New-Object System.Drawing.Point(210, 522)
$cancelButton.Size = New-Object System.Drawing.Size(90, 42)
$cancelButton.Text = "Mbyll"
$cancelButton.Add_Click({ $form.Close() })
$form.Controls.Add($cancelButton)

[void]$form.ShowDialog()
