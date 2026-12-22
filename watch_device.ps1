$adb = "C:\Users\Mir Fawad Ul Haq\AppData\Local\Android\sdk\platform-tools\adb.exe"
$apk = Join-Path $PSScriptRoot 'build/app/outputs/flutter-apk/app-debug.apk'
$api = 'http://127.0.0.1:8000/api/v1'

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "RecallAI Auto-Deployer: Listening for Android Device..." -ForegroundColor Cyan
Write-Host "Please ensure USB Debugging is enabled on your phone." -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Cyan

while ($true) {
    $output = & $adb devices
    if ($output -match "(?m)^([A-Za-z0-9\.\_\-]+)\s+device`$") {
        $device = $Matches[1]
        try {
            $health = Invoke-RestMethod -Uri "$api/ready" -TimeoutSec 5
            if ($health.status -ne 'ready') { throw 'FastAPI is not ready.' }
        } catch {
            throw "The local FastAPI backend isn't ready at $api. Start and configure it before installing the USB development build."
        }
        & $adb -s $device reverse tcp:8000 tcp:8000
        if ($LASTEXITCODE -ne 0) { throw 'Could not set up the Android USB connection to FastAPI.' }
        Push-Location $PSScriptRoot
        try {
            & flutter build apk --debug "--dart-define=API_BASE_URL=$api"
            if ($LASTEXITCODE -ne 0) { throw 'Could not build the USB development APK.' }
        } finally {
            Pop-Location
        }
        Write-Host "`n[✓] Android device detected: $device" -ForegroundColor Green
        Write-Host "[*] Installing fresh RecallAI Debug APK..." -ForegroundColor Cyan
        & $adb -s $device install -r $apk
        if ($LASTEXITCODE -ne 0) { throw 'Could not install the USB development APK.' }
        Write-Host "[*] Launching RecallAI on device..." -ForegroundColor Cyan
        & $adb -s $device shell am start -n "com.summarizeai.summarizeai/com.summarizeai.summarizeai.MainActivity"
        Write-Host "`n[✓] SUCCESS: RecallAI is now running on your phone!" -ForegroundColor Green
        break
    }
    elseif ($output -match "unauthorized") {
        Write-Host "[!] Phone connected but UNAUTHORIZED! Check your phone screen and tap 'Always allow'." -ForegroundColor Magenta
    }
    else {
        Write-Host "." -NoNewline
    }
    Start-Sleep -Seconds 2
}
