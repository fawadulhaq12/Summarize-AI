$ErrorActionPreference = 'Stop'
$path = Join-Path $PSScriptRoot '../../start_defense.ps1'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $path).Path, [ref]$tokens, [ref]$errors)
if ($errors) { throw 'Startup script failed to parse.' }
$functions = $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)
foreach ($function in $functions | Where-Object Name -in 'Invoke-DefenseAdb','ConvertFrom-AdbDevices','Select-DefenseDevice','Get-AdbTransport','Repair-Forwarding','Get-WirelessAdbServices','Update-WirelessConnections') {
    . ([scriptblock]::Create($function.Extent.Text))
}
$devices = @(ConvertFrom-AdbDevices @('List of devices attached','usb-one device product:test','192.0.2.5:5555 device model:phone','emulator-5554 device','bad unauthorized','old offline'))
if ($devices.Count -ne 3) { throw 'Expected exactly three authorized device transports.' }
if ((Select-DefenseDevice $devices '192.0.2.5:5555') -ne '192.0.2.5:5555') { throw 'Wireless selection failed.' }
if (Select-DefenseDevice $devices 'missing') { throw 'Missing target was silently replaced.' }
if ((Select-DefenseDevice @('usb-one','emulator-5554') '') -ne 'usb-one') { throw 'Physical selection failed.' }
$ambiguous = $false
try { Select-DefenseDevice $devices '' } catch { $ambiguous = $_.Exception.Message -match 'Multiple phones' }
if (-not $ambiguous) { throw 'Ambiguous physical target must be rejected.' }
if ((Get-AdbTransport 'device._adb-tls-connect._tcp') -ne 'Wireless ADB' -or (Get-AdbTransport '192.0.2.5:5555') -ne 'Wireless ADB' -or (Get-AdbTransport 'usb-one') -ne 'USB') { throw 'Transport classification failed.' }
Write-Host 'PASS: authorized USB, wireless, offline, unauthorized, emulator, missing and multiple-device selection.'

$adb = (Get-Command powershell.exe).Source
$timer = [Diagnostics.Stopwatch]::StartNew()
$timedOut = Invoke-DefenseAdb @('-NoProfile','-Command','Start-Sleep','-Seconds','6') 400
if ($timedOut.ExitCode -ne -1 -or $timer.Elapsed.TotalSeconds -ge 4) {
    throw 'A stuck CLI operation was not bounded.'
}
Write-Host 'PASS: a stuck ADB CLI call cannot block monitoring indefinitely.'

$script:mapped = $false
$script:calls = 0
function Invoke-DefenseAdb([string[]]$Arguments) {
    if ($Arguments[0] -ne '-s' -or $Arguments[1] -ne '192.0.2.5:5555') { throw 'Forwarding targeted the wrong device.' }
    $lines = @()
    if ($Arguments[3] -eq '--list') {
        if ($script:mapped) { $lines = @('transport tcp:8000 tcp:8000') }
    } elseif ($Arguments[2] -eq 'reverse' -and $Arguments[3] -eq 'tcp:8000' -and $Arguments[4] -eq 'tcp:8000') {
        $script:mapped = $true
        $script:calls++
    } else { throw 'Unexpected ADB call.' }
    [pscustomobject]@{ ExitCode = 0; Lines = $lines }
}
if (-not (Repair-Forwarding '192.0.2.5:5555')) { throw 'Missing mapping was not restored.' }
if (-not (Repair-Forwarding '192.0.2.5:5555') -or $script:calls -ne 1) { throw 'Existing mapping was recreated unnecessarily.' }
$script:mapped = $false
if (-not (Repair-Forwarding '192.0.2.5:5555') -or $script:calls -ne 2) { throw 'Disconnected mapping was not restored.' }
Write-Host 'PASS: device-specific forwarding, existing mapping reuse, and reconnection recovery.'

$script:advertisements = @(
    "paired`t_adb-tls-connect._tcp`t192.0.2.5:37101",
    "unpaired`t_adb-tls-connect._tcp`t192.0.2.8:37102",
    "pairing`t_adb-tls-pairing._tcp`t192.0.2.9:37103"
)
$script:connections = @()
$script:disconnects = @()
function Invoke-DefenseAdb([string[]]$Arguments) {
    if ($Arguments[0] -eq 'mdns') {
        return [pscustomobject]@{ ExitCode = 0; Lines = $script:advertisements }
    }
    if ($Arguments[0] -eq 'connect') {
        $script:connections += $Arguments[1]
    } elseif ($Arguments[0] -eq 'disconnect') {
        $script:disconnects += $Arguments[1]
    } else {
        throw 'Unexpected wireless ADB command.'
    }
    [pscustomobject]@{ ExitCode = 0; Lines = @() }
}
$known = @{}
$nextAttempt = @{}
Update-WirelessConnections @('192.0.2.5:37101') $known $nextAttempt
$script:advertisements[0] = "paired`t_adb-tls-connect._tcp`t192.0.2.5:38901"
Update-WirelessConnections @() $known $nextAttempt
Update-WirelessConnections @() $known $nextAttempt
$script:advertisements[0] = "paired`t_adb-tls-connect._tcp`t192.0.2.5:39100"
Update-WirelessConnections @() $known $nextAttempt @('192.0.2.5:39100', '192.0.2.8:37102')
if ($script:connections.Count -ne 2 -or $script:connections[0] -ne '192.0.2.5:38901' -or
    $script:connections[1] -ne '192.0.2.5:39100' -or
    $script:disconnects.Count -ne 1 -or $script:disconnects[0] -ne '192.0.2.5:39100') {
    throw 'Wireless recovery did not honor the known instance, changed port, or retry delay.'
}
Write-Host 'PASS: an authorized wireless instance is rediscovered after a port change, with bounded reconnect attempts.'
