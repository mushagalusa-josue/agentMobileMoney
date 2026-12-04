param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    if (-not $SkipBuild) {
        flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --no-pub
        if ($LASTEXITCODE -ne 0) { throw 'Flutter web build failed.' }
    }
    if (-not (Test-Path -LiteralPath 'build/web/index.html')) { throw 'Build the web application first.' }
    Write-Host 'MobiFloat: http://testpc.local:8080 (backend auto-discovery on ports 3000 and 8000)'
    python -m http.server 8080 --bind 0.0.0.0 --directory build/web
} finally {
    Pop-Location
}
