[CmdletBinding()]
param([switch]$InstallBackup, [switch]$Once, [switch]$PrepareOnly, [switch]$Monitor, [string]$DeviceSerial)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$backend = Join-Path $root 'backend'
$api = 'http://127.0.0.1:8000/api/v1'
$component = 'com.summarizeai.summarizeai/.MainActivity'
$apk = Join-Path $root 'build/defense/SummarizeAI-USB-debug.apk'
if (-not (Test-Path -LiteralPath $apk -PathType Leaf)) {
    $apk = Join-Path $root 'defense_backup/SummarizeAI-USB-debug.apk'
}
$properties = @{}
$localProperties = Join-Path $root 'android/local.properties'
if (Test-Path -LiteralPath $localProperties) {
    foreach ($line in Get-Content -LiteralPath $localProperties) {
        if ($line -match '^(sdk\.dir|flutter\.sdk)=(.+)$') {
            $properties[$Matches[1]] = $Matches[2].Replace('\\', '\').Replace('\:', ':')
        }
    }
}

$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter -and $properties['flutter.sdk']) {
    $flutter = Get-Command (Join-Path $properties['flutter.sdk'] 'bin/flutter.bat') -ErrorAction SilentlyContinue
}
if ($flutter) { Write-Host "Flutter SDK found at $($flutter.Source)." }
else { Write-Host 'Flutter SDK unavailable. Starting the installed APK does not require it.' }

# Gradle and Android Studio use sdk.dir. Prefer that same platform-tools copy.
$adb = $null
foreach ($sdk in @($properties['sdk.dir'], $env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android/sdk'))) {
    if (-not $sdk) { continue }
    $candidate = Join-Path $sdk 'platform-tools/adb.exe'
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { $adb = $candidate; break }
}
if (-not $adb) {
    $adb = (Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}
if (-not $adb) { throw 'ADB not found. Set ANDROID_HOME or add Android platform-tools to PATH.' }
if ($InstallBackup -and -not (Test-Path -LiteralPath $apk -PathType Leaf)) { throw "Backup APK missing at $apk" }

function Test-DefenseBackend {
    try {
        $health = Invoke-RestMethod -Uri "$api/health" -TimeoutSec 3
        $ready = Invoke-RestMethod -Uri "$api/ready" -TimeoutSec 3
        return $health.status -eq 'healthy' -and $ready.status -eq 'ready' -and
            $health.app_name -eq 'Summarize AI API' -and $ready.app_name -eq $health.app_name
    } catch { return $false }
}

function Start-DefenseBackend {
    $mutex = New-Object System.Threading.Mutex($false, 'Local\SummarizeAI-Backend-8000')
    $locked = $false
    try {
    try { $locked = $mutex.WaitOne(45000) } catch [System.Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { throw 'Another backend startup did not finish in time.' }
if (-not (Test-DefenseBackend)) {
    if (Get-NetTCPConnection -LocalPort 8000 -State Listen -ErrorAction SilentlyContinue) {
        for ($attempt = 0; $attempt -lt 3; $attempt++) {
            Start-Sleep -Seconds 2
            if (Test-DefenseBackend) { return }
        }
        throw 'Port 8000 is already in use and FastAPI is not ready. Check the existing service before starting another process.'
    }
    $python = Join-Path $backend '.venv/Scripts/python.exe'
    if (-not (Test-Path -LiteralPath $python)) { throw 'The existing backend virtual environment was not found.' }
    $logDir = Join-Path $root 'build/defense'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $env:STUDY_WEB_PUSH_ENABLED = 'false'
    $started = Start-Process -FilePath $python -WorkingDirectory $backend -ArgumentList '-m','uvicorn','app.main:app','--host','127.0.0.1','--port','8000' -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $logDir 'fastapi.stdout.log') -RedirectStandardError (Join-Path $logDir 'fastapi.stderr.log')
    $ready = $false
    for ($i = 0; $i -lt 25; $i++) {
        if (Test-DefenseBackend) { $ready = $true; break }
        if ($started.HasExited) { break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $ready) { throw "FastAPI did not become ready. Check $logDir\fastapi.stderr.log." }
}
    } finally {
        if ($locked) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}

function Invoke-DefenseAdb([string[]]$Arguments, [int]$TimeoutMs = 3000) {
    if ($Arguments -match '\s') { throw 'Unexpected whitespace in an ADB transport argument.' }
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $adb
    $info.Arguments = $Arguments -join ' '
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $child = [System.Diagnostics.Process]::Start($info)
    try {
        $stdout = $child.StandardOutput.ReadToEndAsync()
        $stderr = $child.StandardError.ReadToEndAsync()
        if (-not $child.WaitForExit($TimeoutMs)) {
            # Stop this CLI call. Leave the ADB server and other transports alone.
            if (-not $child.HasExited) {
                try { $child.Kill() } catch [System.InvalidOperationException] {}
            }
            return [pscustomobject]@{ ExitCode = -1; Lines = @() }
        }
        if (-not [System.Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), 500)) {
            return [pscustomobject]@{ ExitCode = -1; Lines = @() }
        }
        $null = $stderr.GetAwaiter().GetResult()
        return [pscustomobject]@{
            ExitCode = $child.ExitCode
            Lines = $stdout.GetAwaiter().GetResult() -split '\r?\n'
        }
    } finally {
        $child.Dispose()
    }
}

function Get-AdbDeviceList {
    $result = Invoke-DefenseAdb @('devices', '-l')
    if ($result.ExitCode -ne 0) { throw 'ADB device discovery failed or timed out.' }
    return $result.Lines
}

function Get-AuthorizedDevices {
    ConvertFrom-AdbDevices (Get-AdbDeviceList)
}

function ConvertFrom-AdbDevices($list) {
    foreach ($line in $list) {
        if ($line -match '^([^\s]+)\s+device(?:\s|$)') { $Matches[1] }
    }
}

function Select-DefenseDevice($devices, [string]$serial) {
    $phones = @($devices | Where-Object { $_ -notmatch '^emulator-' })
    if ($serial) {
        if ($phones -contains $serial) { return $serial }
        return
    }
    if ($phones.Count -eq 1) { return $phones[0] }
    if ($phones.Count -gt 1) { throw "Multiple phones connected. Run with -DeviceSerial and one of: $($phones -join ', ')" }
}

function Get-AdbTransport([string]$serial) {
    if ($serial -match '^emulator-') { return 'Emulator' }
    if ($serial -match ':|\._adb-tls-connect\._tcp') { return 'Wireless ADB' }
    return 'USB'
}

function Repair-Forwarding([string]$serial) {
    $mappings = Invoke-DefenseAdb @('-s', $serial, 'reverse', '--list')
    if ($mappings.ExitCode -ne 0) { return $false }
    if (-not ($mappings.Lines -match '\btcp:8000\s+tcp:8000\s*$')) {
        $repair = Invoke-DefenseAdb @('-s', $serial, 'reverse', 'tcp:8000', 'tcp:8000')
        if ($repair.ExitCode -ne 0) { return $false }
        $mappings = Invoke-DefenseAdb @('-s', $serial, 'reverse', '--list')
        if ($mappings.ExitCode -ne 0 -or -not ($mappings.Lines -match '\btcp:8000\s+tcp:8000\s*$')) { return $false }
        Write-Host "$(Get-AdbTransport $serial) reverse forwarding restored for $serial."
    }
    return $true
}

function Get-WirelessAdbServices($lines) {
    foreach ($line in $lines) {
        if ($line -match '^\s*(\S+)\s+_adb-tls-connect\._tcp\s+(\S+:\d+)\s*$') {
            [pscustomobject]@{ Instance = $Matches[1]; Endpoint = $Matches[2] }
        }
    }
}

function Update-WirelessConnections($devices, [hashtable]$known, [hashtable]$nextAttempt, $offline = @()) {
    $advertisements = Invoke-DefenseAdb @('mdns', 'services')
    if ($advertisements.ExitCode -ne 0) { return }
    foreach ($service in @(Get-WirelessAdbServices $advertisements.Lines)) {
        $serial = "$($service.Instance)._adb-tls-connect._tcp"
        if ($devices -contains $serial -or $devices -contains $service.Endpoint) {
            $known[$service.Instance] = $true
            $nextAttempt.Remove($service.Instance)
            continue
        }
        $previous = $nextAttempt[$service.Instance]
        if ($known.ContainsKey($service.Instance) -and
            (-not $previous -or $previous.Endpoint -ne $service.Endpoint -or
                (Get-Date) -ge $previous.After)) {
            $nextAttempt[$service.Instance] = @{
                Endpoint = $service.Endpoint
                After = (Get-Date).AddSeconds(15)
            }
            if ($offline -contains $service.Endpoint) {
                # An offline TCP transport can make 'adb connect' return
                # "already connected" without creating a usable connection.
                $null = Invoke-DefenseAdb @('disconnect', $service.Endpoint)
            } elseif ($offline -contains $serial) {
                $null = Invoke-DefenseAdb @('-s', $serial, 'reconnect')
            }
            # adb still requires the existing wireless pairing and authorization.
            $null = Invoke-DefenseAdb @('connect', $service.Endpoint)
        }
    }
}

function Start-DefenseMonitor {
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $PSCommandPath + '"'),'-PrepareOnly','-Monitor'
}

function Invoke-DefenseMonitor {
    $mutex = New-Object System.Threading.Mutex($false, 'Local\SummarizeAI-ADB-Monitor')
    $owned = $false
    try {
        try { $owned = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $owned = $true }
        if (-not $owned) { return }
        $logDir = Join-Path $root 'build/defense'
        New-Item -ItemType Directory -Force -Path $logDir | Out-Null
        $log = Join-Path $logDir 'monitor.log'
        $wirelessRegistry = Join-Path $logDir 'paired-wireless.txt'
        $known = @{}
        if (Test-Path -LiteralPath $wirelessRegistry) {
            foreach ($instance in Get-Content -LiteralPath $wirelessRegistry) {
                if ($instance -match '^[a-zA-Z0-9_-]+$') { $known[$instance] = $true }
            }
        }
        $nextAttempt = @{}
        $forwardFailures = @{}
        $nextTransportReset = @{}
        $nextBackendCheck = Get-Date
        $nextWirelessCheck = Get-Date
        $backendDelay = 2
        $lastAdbError = ''
        while ($true) {
            $devices = @()
            try {
                $deviceList = @(Get-AdbDeviceList)
                $devices = @(ConvertFrom-AdbDevices $deviceList)
                if ((Get-Date) -ge $nextWirelessCheck) {
                    $nextWirelessCheck = (Get-Date).AddSeconds(5)
                    $previousCount = $known.Count
                    $offline = @(
                        foreach ($line in $deviceList) {
                            if ($line -match '^(\S+)\s+offline(?:\s|$)') { $Matches[1] }
                        }
                    )
                    Update-WirelessConnections $devices $known $nextAttempt $offline
                    if ($known.Count -ne $previousCount) {
                        $known.Keys | Sort-Object | Set-Content -LiteralPath $wirelessRegistry
                    }
                }
                foreach ($serial in $devices) {
                    try {
                        if (Repair-Forwarding $serial) {
                            $forwardFailures.Remove($serial)
                            $nextTransportReset.Remove($serial)
                        } else {
                            Write-Warning "ADB reverse is temporarily unavailable for $serial."
                            $forwardFailures[$serial] = 1 + [int]$forwardFailures[$serial]
                            if ((Get-AdbTransport $serial) -eq 'Wireless ADB' -and
                                $forwardFailures[$serial] -ge 2 -and
                                (-not $nextTransportReset[$serial] -or (Get-Date) -ge $nextTransportReset[$serial])) {
                                $nextTransportReset[$serial] = (Get-Date).AddSeconds(20)
                                if ($serial -match ':\d+$') {
                                    $null = Invoke-DefenseAdb @('disconnect', $serial)
                                    $null = Invoke-DefenseAdb @('connect', $serial)
                                } else {
                                    $null = Invoke-DefenseAdb @('-s', $serial, 'reconnect')
                                }
                            }
                        }
                    } catch {
                        Write-Warning "ADB reverse is temporarily unavailable for $serial."
                    }
                }
                $lastAdbError = ''
            } catch {
                if ($lastAdbError -ne $_.Exception.Message) {
                    $lastAdbError = $_.Exception.Message
                    Add-Content -LiteralPath $log "$(Get-Date -Format o) $lastAdbError"
                }
            }
            if ((Get-Date) -ge $nextBackendCheck) {
                # The development backend remains monitored independently of ADB.
                try {
                    Start-DefenseBackend
                    $backendDelay = 2
                    $nextBackendCheck = (Get-Date).AddSeconds(5)
                } catch {
                    Add-Content -LiteralPath $log "$(Get-Date -Format o) $($_.Exception.Message)"
                    $nextBackendCheck = (Get-Date).AddSeconds($backendDelay)
                    $backendDelay = [Math]::Min($backendDelay * 2, 30)
                }
            }
            Start-Sleep -Seconds 2
        }
    } finally {
        if ($owned) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}

if ($Monitor) {
    Invoke-DefenseMonitor
    return
}

if ($PrepareOnly) {
    Start-DefenseMonitor
    try {
        $devices = @(Get-AuthorizedDevices)
    } catch {
        Write-Warning 'ADB did not respond. The background monitor will retry discovery.'
        return
    }
    if ($devices.Count -gt 0) {
        Start-DefenseBackend
        foreach ($serial in $devices) {
            try {
                if (-not (Repair-Forwarding $serial)) {
                    Write-Warning "ADB reverse could not yet be restored for $serial. Monitoring will retry."
                }
            } catch {
                Write-Warning "ADB reverse could not yet be restored for $serial. Monitoring will retry."
            }
        }
        Write-Host 'FastAPI is ready. The monitor will maintain forwarding; Flutter installs only on its selected device.'
    }
    return
}

Start-DefenseBackend
Start-DefenseMonitor
Write-Host "FastAPI reports healthy and ready at $api" -ForegroundColor Green

$launched = $false
$waiting = $false
$lastSerial = $null
do {
    $serial = Select-DefenseDevice @(Get-AuthorizedDevices) $DeviceSerial
    if (-not $serial) {
        $launched = $false
        if (-not $waiting) {
            Write-Host 'Waiting for an authorized USB or paired wireless phone.' -ForegroundColor Yellow
            & $adb devices -l
            $waiting = $true
        }
        if ($Once) { exit 2 }
        Start-Sleep -Seconds 2
        continue
    }
    $waiting = $false
    if (-not (Repair-Forwarding $serial)) { $launched = $false; if ($Once) { exit 3 }; Start-Sleep -Seconds 2; continue }
    if ($lastSerial -ne $serial) { $launched = $false; $lastSerial = $serial }
    if (-not $launched) {
        $installed = & $adb -s $serial shell pm path com.summarizeai.summarizeai
        if ($LASTEXITCODE -ne 0) { throw 'Could not verify the installed application.' }
        if ($InstallBackup -or -not ($installed -match '^package:')) {
            if (-not (Test-Path -LiteralPath $apk -PathType Leaf)) { throw "Verified backup APK missing at $apk" }
            $install = & $adb -s $serial install -r $apk
            if ($LASTEXITCODE -ne 0 -or $install -notcontains 'Success') { throw "APK install failed. $install" }
            $InstallBackup = $false
        }
        $launch = & $adb -s $serial shell am start -n $component
        if ($LASTEXITCODE -ne 0 -or $launch -match 'Error|Exception') { throw "Summarize AI could not launch. $launch" }
        Write-Host "Backend healthy, $(Get-AdbTransport $serial) reverse mapping verified for $serial, and Summarize AI launched." -ForegroundColor Green
        $launched = $true
    }
    if (-not $Once) { Start-Sleep -Seconds 2 }
} while (-not $Once)
