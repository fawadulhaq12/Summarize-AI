# Builds the existing Flutter app for a remote HTTPS API; no source edits.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$BackendUrl,
    [string]$ProjectRoot = 'C:\Users\Projects\SummarizeAi'
)
$ErrorActionPreference = 'Stop'
$api = $BackendUrl.Trim().TrimEnd('/')
$api = $api -replace '/api/v1$', ''
$uri = [Uri]$api
if (-not $uri.IsAbsoluteUri -or $uri.Scheme -ne 'https' -or $uri.IsLoopback -or $uri.AbsolutePath -ne '/' -or $uri.Query -or $uri.Fragment -or $uri.UserInfo) { throw 'Provide the public HTTPS backend origin, not localhost or a URL with a path.' }
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
if (-not (Test-Path (Join-Path $root 'pubspec.yaml'))) { throw 'Project root must contain pubspec.yaml.' }
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter is not available in this terminal.' }
foreach ($endpoint in @('health','ready')) {
    $response = Invoke-RestMethod -Uri "$api/api/v1/$endpoint" -TimeoutSec 120
    $expected = if ($endpoint -eq 'health') { 'healthy' } else { 'ready' }
    if ($response.status -ne $expected) { throw "Backend $endpoint did not report $expected." }
}
Write-Host 'Public backend health and readiness passed.'
# Read only the public client configuration, never service-role or Gemini keys.
$public = @{}
$envFile = Join-Path $root 'backend\.env'
if (Test-Path $envFile) {
    foreach ($line in Get-Content -LiteralPath $envFile) {
        if ($line -match '^\s*(SUPABASE_URL|SUPABASE_ANON_KEY)\s*=\s*(.*?)\s*$') {
            $public[$Matches[1]] = $Matches[2].Trim().Trim('"').Trim("'")
        }
    }
}
foreach ($name in @('SUPABASE_URL','SUPABASE_ANON_KEY')) {
    $value = [Environment]::GetEnvironmentVariable($name)
    if ($value) { $public[$name] = $value }
    if (-not $public[$name]) { throw "Missing public client setting $name. Ask Codex to resolve the existing client configuration locally." }
}
$key = $public['SUPABASE_ANON_KEY']
if ($key.StartsWith('sb_secret_')) { throw 'A secret key cannot be included in a web build.' }
if (-not $key.StartsWith('sb_publishable_')) {
    try {
        $parts = $key.Split('.')
        if ($parts.Length -ne 3) { throw 'Invalid JWT' }
        $payload = $parts[1].Replace('-','+').Replace('_','/')
        $payload += '=' * ((4 - $payload.Length % 4) % 4)
        $claims = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json
        if ($claims.role -ne 'anon') { throw 'Not anon' }
    } catch { throw 'SUPABASE_ANON_KEY is not a recognized public anon or publishable key. Verify locally before building.' }
}
Push-Location $root
try {
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
    & flutter build web --release "--dart-define=API_BASE_URL=$api/api/v1" "--dart-define=SUPABASE_URL=$($public['SUPABASE_URL'])" "--dart-define=SUPABASE_ANON_KEY=$key"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter web build failed.' }
    $output = Join-Path $root 'build\web'
    if (-not (Test-Path (Join-Path $output 'index.html'))) { throw 'Web output is missing index.html.' }
    # Add a deployment-only SPA fallback if none is already present.
    $redirects = Join-Path $output '_redirects'
    if (-not (Test-Path $redirects)) { Set-Content -LiteralPath $redirects -Value '/* /index.html 200' -Encoding Ascii }
    Write-Host "Build ready: $output"
    Write-Host 'Upload only this build folder to your authorized static hosting account. Configure the exact deployed origin in backend CORS and Supabase Auth redirects before sharing.'
} finally { Pop-Location }
