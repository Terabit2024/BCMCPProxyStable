$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $repositoryRoot "Auth\AuthenticationService.cs"
$source = Get-Content -LiteralPath $sourcePath -Raw
$optionsSource = Get-Content -LiteralPath (Join-Path $repositoryRoot "Models\ConfigOptions.cs") -Raw

if ($optionsSource -notmatch 'https://api\.businesscentral\.dynamics\.com/user_impersonation') {
    throw "The default delegated Business Central scope must be user_impersonation."
}

if ($optionsSource -match 'DefaultTokenScope\s*=\s*"https://api\.businesscentral\.dynamics\.com/\.default"') {
    throw "The .default scope can re-request unconsented static permissions and must not be the default."
}

if ($source -notmatch 'foreach \(var account in accounts\)') {
    throw "Authentication must try every cached Microsoft account."
}

if ($source -notmatch 'if \(!configOptions\.Login\)') {
    throw "Background MCP authentication must guard interactive Device Login."
}

if ($source -notmatch 'no browser will be opened from the Claude background process') {
    throw "The background-login recovery message is missing."
}

$unsafeLogPatterns = @(
    'logger\.Log(?:Information|Warning|Error)\([^;]*deviceCodeResult\.UserCode',
    'logger\.Log(?:Information|Warning|Error)\([^;]*\{Code\}'
)
foreach ($pattern in $unsafeLogPatterns) {
    if ($source -match $pattern) {
        throw "A temporary device code may be exposed in application logs."
    }
}

Write-Host "Authentication behavior tests passed."
