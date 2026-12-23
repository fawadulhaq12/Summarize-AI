$ErrorActionPreference = 'Stop'
$backend = Join-Path $PSScriptRoot 'backend'
$python = Join-Path $backend '.venv/Scripts/python.exe'
$api = 'http://127.0.0.1:8000/api/v1'

function Test-Backend {
    try { return (Invoke-RestMethod -Uri "$api/ready" -TimeoutSec 2).status -eq 'ready' }
    catch { return $false }
}

$started = $null
Push-Location $PSScriptRoot
try {
    if (-not (Test-Backend)) {
        if (-not (Test-Path -LiteralPath $python)) { throw 'Create the backend virtual environment and install backend/requirements.txt first.' }
        $started = Start-Process -FilePath $python -WorkingDirectory $backend -ArgumentList '-m','uvicorn','app.main:app','--host','127.0.0.1','--port','8000' -PassThru -WindowStyle Hidden
        $ready = $false
        for ($i = 0; $i -lt 25; $i++) {
            if (Test-Backend) { $ready = $true; break }
            if ($started.HasExited) { break }
            Start-Sleep -Milliseconds 500
        }
        if (-not $ready) { throw 'FastAPI did not become ready. Check backend configuration and whether port 8000 is occupied.' }
    }
    & flutter run -d chrome --web-port=7357 "--dart-define=API_BASE_URL=$api"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter could not start Chrome.' }
} finally {
    if ($started -and -not $started.HasExited) { Stop-Process -Id $started.Id }
    Pop-Location
}
