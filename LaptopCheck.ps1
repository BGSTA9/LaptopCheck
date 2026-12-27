# LaptopCheck.ps1 - health check for a second-hand Windows laptop
# Run from an administrator PowerShell window. See README.md.

$LcDir       = 'C:\LaptopCheck'
$LcInstalled = Join-Path $LcDir 'installed-by-script.txt'
$LcTools     = 'CrystalDewWorld.CrystalDiskInfo', 'OCBase.OCCT.Personal', 'Maxon.CinebenchR23'

function Write-LcTitle($Text) { Write-Host "`n--- $Text ---" -ForegroundColor Cyan }

function Write-LcResult($Level, $Text) {
    $colour = @{ GOOD = 'Green'; CHECK = 'Yellow'; BAD = 'Red'; INFO = 'Gray' }[$Level]
    Write-Host ("[{0}] {1}" -f $Level, $Text) -ForegroundColor $colour
}

function Get-LcEvents($Filter) {
    $Filter.LogName = 'System'
    @(Get-WinEvent -FilterHashtable $Filter -MaxEvents 50 -ErrorAction SilentlyContinue)
}

function Invoke-LcReport {
    New-Item -ItemType Directory -Force $LcDir | Out-Null
    Start-Transcript (Join-Path $LcDir 'report.txt') | Out-Null
    try {
        Write-LcTitle 'MODEL AND SERIAL'
        Get-CimInstance Win32_ComputerSystem | Format-List Manufacturer, Model | Out-Host
        Get-CimInstance Win32_BIOS | Format-List SerialNumber, SMBIOSBIOSVersion | Out-Host

        Write-LcTitle 'CPU, GPU, RAM (compare with the listing)'
        Get-CimInstance Win32_Processor | Format-List Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed | Out-Host
        Get-CimInstance Win32_VideoController | Format-List Name, DriverVersion, Status | Out-Host
        Get-CimInstance Win32_PhysicalMemory |
            Format-Table Manufacturer, PartNumber, @{n = 'GB'; e = { $_.Capacity / 1GB } }, ConfiguredClockSpeed | Out-Host

        Write-LcTitle 'SSD'
        foreach ($disk in Get-PhysicalDisk) {
            $r = $disk | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
            $size = [math]::Round($disk.Size / 1GB)
            Write-Host ("{0} ({1}, {2} GB)" -f $disk.FriendlyName, $disk.MediaType, $size)
            $r | Format-List Wear, PowerOnHours, Temperature, ReadErrorsTotal, WriteErrorsTotal | Out-Host
            if ($disk.HealthStatus -eq 'Healthy') { Write-LcResult GOOD 'Windows reports this drive as healthy' }
            else { Write-LcResult BAD "Windows reports this drive as $($disk.HealthStatus)" }
            if ($null -eq $r -or $null -eq $r.Wear) { Write-LcResult INFO 'Wear not reported. Use CrystalDiskInfo.' }
            elseif ($r.Wear -gt 50) { Write-LcResult CHECK "$($r.Wear)% of rated life used" }
            else { Write-LcResult GOOD "$($r.Wear)% of rated life used (confirm in CrystalDiskInfo)" }
        }

        Write-LcTitle 'BATTERY'
        $html = Join-Path $LcDir 'battery.html'
        $xml  = Join-Path $LcDir 'battery.xml'
        powercfg /batteryreport /output $html | Out-Null
        powercfg /batteryreport /xml /output $xml | Out-Null
        $batteries = @()
        if (Test-Path $xml) {
            [xml]$b = Get-Content $xml
            $batteries = @($b.BatteryReport.Batteries.Battery | Where-Object { $_ -and [double]$_.DesignCapacity -gt 0 })
        }
        if (-not $batteries) { Write-LcResult CHECK 'No battery data found' }
        foreach ($bat in $batteries) {
            $health = [math]::Round(100 * [double]$bat.FullChargeCapacity / [double]$bat.DesignCapacity)
            $level = if ($health -ge 80) { 'GOOD' } elseif ($health -ge 60) { 'CHECK' } else { 'BAD' }
            Write-LcResult $level "Battery health $health%, cycles: $($bat.CycleCount) (0 or blank = not reported)"
        }

        Write-LcTitle 'DEVICES WITH PROBLEMS'
        $devices = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
        if ($devices) {
            $devices | Format-Table Name, ConfigManagerErrorCode | Out-Host
            Write-LcResult CHECK "$($devices.Count) device(s) with a problem or disabled"
        }
        else { Write-LcResult GOOD 'None' }

        Write-LcTitle 'CRASH HISTORY'
        $installed = (Get-CimInstance Win32_OperatingSystem).InstallDate
        Write-LcResult INFO "Windows installed: $installed. If recent, older crashes are not visible."
        $checks = [ordered]@{
            'Hardware errors (WHEA)'          = @{ ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = 1, 2, 3 }
            'Unexpected shutdowns (Power 41)' = @{ ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 }
            'Blue screens'                    = @{ ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting' }
        }
        foreach ($name in $checks.Keys) {
            $found = Get-LcEvents $checks[$name]
            if ($found) {
                Write-LcResult CHECK "${name}: $($found.Count)"
                $found | Select-Object -First 5 | Format-Table TimeCreated, Id, Message -Wrap | Out-Host
            }
            else { Write-LcResult GOOD "${name}: 0" }
        }
    }
    finally { Stop-Transcript | Out-Null }
    Write-Host "`nSaved in $LcDir (report.txt and battery.html)"
}

function Install-LcTools {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-LcResult CHECK 'winget is missing. Download from crystalmark.info, ocbase.com and maxon.net.'
        return
    }
    New-Item -ItemType Directory -Force $LcDir | Out-Null
    foreach ($id in $LcTools) {
        # --source winget avoids the Microsoft Store agreement prompt, which would be hidden here
        winget list -e --id $id --source winget | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-LcResult INFO "$id is already installed"; continue }
        winget install -e --id $id --source winget | Out-Host
        if ($LASTEXITCODE -eq 0) { Add-Content $LcInstalled $id }
        else { Write-LcResult CHECK "$id did not install. Download it from its official site." }
    }
}

function Start-LcGpuMonitor {
    if (-not (Get-Command nvidia-smi -ErrorAction SilentlyContinue)) {
        Write-LcResult CHECK 'nvidia-smi not found. Read the GPU temperature in OCCT instead.'
        return
    }
    $command = 'nvidia-smi --query-gpu=name,temperature.gpu,clocks.sm,power.draw,utilization.gpu --format=csv -l 2'
    Start-Process powershell -ArgumentList '-NoExit', '-Command', $command
    Write-Host @'
GPU monitor opened in a new window. With the charger plugged in, run one at a time:
  1. Cinebench R23 Multi Core   10 min
  2. OCCT VRAM                  10 min      must show 0 errors
  3. OCCT Memory                10-15 min   must show 0 errors
  4. OCCT Power                 10 min      must not shut down
Stop if the CPU stays near 100 C with clocks below base speed, or you smell burning.
Then choose option 4 in this menu.
'@
}

function Show-LcNewErrors {
    Write-LcTitle 'ERRORS IN THE LAST 2 HOURS'
    $since = (Get-Date).AddHours(-2)
    $found = @(Get-LcEvents @{ Level = 1, 2; StartTime = $since })
    # Corrected hardware errors, GPU driver resets and disk retries are logged as warnings
    $warnings = @(Get-LcEvents @{ ProviderName = 'Microsoft-Windows-WHEA-Logger', 'Display', 'disk'; Level = 3; StartTime = $since })
    if (-not $found -and -not $warnings) { Write-LcResult GOOD 'None'; return }
    $found + $warnings | Format-Table TimeCreated, ProviderName, Id, Message -Wrap | Out-Host
    $serious = @($found | Where-Object { $_.ProviderName -match 'WHEA|nvlddmkm|^disk$|Kernel-Power|WER-SystemErrorReporting' })
    if ($serious) { Write-LcResult BAD "$($serious.Count) may be hardware related (WHEA, nvlddmkm, disk, Kernel-Power, blue screen)" }
    if ($warnings) { Write-LcResult CHECK "$($warnings.Count) hardware warning(s) (corrected errors, GPU driver resets, disk retries)" }
    if (-not $serious -and -not $warnings) { Write-LcResult INFO 'None from the usual hardware sources' }
}

function Show-LcRamResult {
    $found = Get-LcEvents @{ ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results' }
    if ($found) { $found | Select-Object -First 2 | Format-List TimeCreated, Message | Out-Host }
    else { Write-LcResult INFO 'No result yet. Run option 5, or wait a minute after the restart.' }
}

function Remove-LcFiles {
    if ((Read-Host "Uninstall tools this script added and delete $LcDir, including the report? (y/n)") -ne 'y') { return }
    if (Test-Path $LcInstalled) {
        foreach ($id in Get-Content $LcInstalled) {
            winget uninstall -e --id $id --source winget | Out-Host
            if ($LASTEXITCODE -ne 0) { Write-LcResult CHECK "$id did not uninstall. Remove it in Settings > Apps." }
        }
    }
    if (Test-Path $LcDir) { Remove-Item $LcDir -Recurse -Force }
    Write-Host 'Done.'
}

function Start-LaptopCheck {
    $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-LcResult BAD 'Not running as administrator. Right-click Start, choose Terminal (Admin), and try again.'
        return
    }
    while ($true) {
        Write-Host @'

===== LAPTOP CHECK =====
1  Health report
2  Install test tools
3  GPU monitor and stress test steps
4  Errors since the stress tests
5  Windows RAM test (restarts the laptop)
6  RAM test result
7  Clean up
Q  Quit
'@
        switch (Read-Host 'Choose') {
            '1' { Invoke-LcReport }
            '2' { Install-LcTools }
            '3' { Start-LcGpuMonitor }
            '4' { Show-LcNewErrors }
            '5' { mdsched }
            '6' { Show-LcRamResult }
            '7' { Remove-LcFiles }
            'q' { return }
        }
    }
}

Start-LaptopCheck
