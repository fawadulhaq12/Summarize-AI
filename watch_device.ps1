$adb = "C:\Users\Mir Fawad Ul Haq\AppData\Local\Android\sdk\platform-tools\adb.exe"
$apk = "C:\Users\Projects\SummarizeAi\build\app\outputs\flutter-apk\app-debug.apk"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "RecallAI Auto-Deployer: Listening for Android Device..." -ForegroundColor Cyan
Write-Host "Please ensure USB Debugging is enabled on your phone." -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Cyan

while ($true) {
    $output = & $adb devices
    if ($output -match "(?m)^([A-Za-z0-9\.\_\-]+)\s+device`$") {
        $device = $Matches[1]
        Write-Host "`n[✓] Android device detected: $device" -ForegroundColor Green
        Write-Host "[*] Installing fresh RecallAI Debug APK..." -ForegroundColor Cyan
        & $adb -s $device install -r $apk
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
