$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $repositoryRoot "Auth\AuthenticationService.cs"
$source = Get-Content -LiteralPath $sourcePath -Raw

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
