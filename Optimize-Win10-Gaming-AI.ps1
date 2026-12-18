#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Tailored Windows 10 Gaming & AI Optimizer based on boot disk I/O capture.
    - Creates a System Restore point
    - Sets High/Ultimate Performance power plan
    - Disables confirmed non-essential & boot-heavy services (including DPS, CDPSvc, TrkWks)
    - Disables telemetry scheduled tasks, P2P Delivery Optimization, and SearchApp web/Cortana hooks
    - Throttles Microsoft Defender catch-up scans (keeps real-time protection ON)
#>

Write-Host "=== Windows 10 Gaming & AI Optimizer (v1.0) ===" -ForegroundColor Cyan

# OPTIONAL: Add trusted game/AI folders to skip real-time Defender scanning (NOT Downloads/Temp)
$defenderExclusions = @(
    # "C:\Games",
    # "D:\SteamLibrary",
    # "D:\AI-Models"
)

# 1. Create a System Restore Point (best-effort)
try {
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
    Checkpoint-Computer -Description "Pre-Gaming-AI-Optimization" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
    Write-Host "[OK] System Restore Point created." -ForegroundColor Green
}
catch {
    Write-Warning "Restore point skipped ($($_.Exception.Message)). Ensure System Protection is enabled."
}

# 2. Activate Ultimate Performance or High Performance power plan
$ultimatePlan = powercfg /list | Select-String -Pattern "Ultimate Performance"
if ($ultimatePlan) {
    powercfg /setactive (($ultimatePlan.ToString() -split '\s+')[3])
    Write-Host "[OK] Activated Ultimate Performance power plan." -ForegroundColor Green
}
else {
    $highPerfPlan = powercfg /list | Select-String -Pattern "High performance"
    if ($highPerfPlan) {
        powercfg /setactive (($highPerfPlan.ToString() -split '\s+')[3])
        Write-Host "[OK] Activated High Performance power plan." -ForegroundColor Green
    }
}

# 3. Services to STOP & DISABLE
$servicesToDisable = @(
    # --- Original targets (confirmed stopped in capture) ---
    "DiagTrack",             # Connected User Experiences and Telemetry
    "dmwappushservice",      # WAP Push Message Routing Service
    "MapsBroker",            # Downloaded Maps Manager
    "lfsvc",                 # Geolocation Service
    "RetailDemo",            # Retail Demo Service
    "WMPNetworkSvc",         # Windows Media Player Network Sharing
    "Fax",                   # Fax
    "XblAuthManager",        # Xbox Live Auth Manager (comment out if using Xbox/Game Pass)
    "XblGameSave",           # Xbox Live Game Save (comment out if using Xbox/Game Pass)
    "XboxNetApiSvc",         # Xbox Live Networking (comment out if using Xbox multiplayer)
    "RemoteRegistry",        # Remote Registry
    "WSearch",               # Windows Search Indexer (comment out if you need indexed file search)
    "SysMain",               # Superfetch (upgraded to Disabled to prevent HDD thrashing)

    # --- New targets confirmed running in Win10-NextBoot-Services.csv ---
    "DPS",                   # Diagnostic Policy Service (54.6 MB at boot - #3 disk hitter!)
    "WdiServiceHost",        # Diagnostic Service Host (paired with DPS)
    "WdiSystemHost",         # Diagnostic System Host (paired with DPS)
    "CDPSvc",                # Connected Devices Platform Service (cross-device sync)
    "TrkWks",                # Distributed Link Tracking Client (NTFS LAN link tracking)
    "TapiSrv"                # Telephony (legacy dial-up / VoIP)
)

# 4. Services to set to Manual (and stop immediately if idle)
$servicesToManual = @(
    "Spooler",               # Print Spooler (starts on demand when printing)
    "PrintNotify",           # Printer Extensions and Notifications
    "TabletInputService",    # Touch Keyboard & Handwriting (was running in capture)
    "wisvc",                 # Windows Insider Service
    "icssvc"                 # Windows Mobile Hotspot Service
)

foreach ($svcName in $servicesToDisable) {
    $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($svc) {
        try {
            Stop-Service -Name $svcName -Force -ErrorAction SilentlyContinue
            Set-Service -Name $svcName -StartupType Disabled -ErrorAction Stop
            Write-Host "[DISABLED] $svcName ($($svc.DisplayName))" -ForegroundColor Yellow
        }
        catch {
            Write-Warning "Failed to disable $svcName : $($_.Exception.Message)"
        }
    }
}

foreach ($svcName in $servicesToManual) {
    $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($svc) {
        try {
            Set-Service -Name $svcName -StartupType Manual -ErrorAction Stop
            Write-Host "[MANUAL]   $svcName ($($svc.DisplayName))" -ForegroundColor Gray
        }
        catch {
            Write-Warning "Failed to set $svcName to Manual: $($_.Exception.Message)"
        }
    }
}

# 5. Disable Telemetry & CompatTelRunner Scheduled Tasks
$tasksToDisable = @(
    @{ Path = "\Microsoft\Windows\Application Experience\"; Name = "Microsoft Compatibility Appraiser" },
    @{ Path = "\Microsoft\Windows\Application Experience\"; Name = "ProgramDataUpdater" },
    @{ Path = "\Microsoft\Windows\Customer Experience Improvement Program\"; Name = "Consolidator" },
    @{ Path = "\Microsoft\Windows\Customer Experience Improvement Program\"; Name = "UsbCeip" }
)

foreach ($t in $tasksToDisable) {
    try {
        Disable-ScheduledTask -TaskPath $t.Path -TaskName $t.Name -ErrorAction Stop | Out-Null
        Write-Host "[TASK OFF] $($t.Name)" -ForegroundColor Yellow
    }
    catch {
        Write-Warning "Skipped task $($t.Name): $($_.Exception.Message)"
    }
}

# 6. Registry policies: Telemetry floor, Delivery Optimization (no P2P), SearchApp web/Cortana off
$regSettings = @(
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "AllowTelemetry"; Value = 0 },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"; Name = "DODownloadMode"; Value = 0 },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "AllowCortana"; Value = 0 },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "DisableWebSearch"; Value = 1 },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "ConnectedSearchUseWeb"; Value = 0 },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "BingSearchEnabled"; Value = 0 },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "CortanaConsent"; Value = 0 }
)

foreach ($r in $regSettings) {
    try {
        New-Item -Path $r.Path -Force -ErrorAction Stop | Out-Null
        Set-ItemProperty -Path $r.Path -Name $r.Name -Value $r.Value -Type DWord -ErrorAction Stop
        Write-Host "[POLICY]   $($r.Name) = $($r.Value)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed to set $($r.Name): $($_.Exception.Message)"
    }
}

# 7. Throttle Microsoft Defender boot catch-up scans (keeps real-time protection ON!)
try {
    Set-MpPreference -DisableCatchupQuickScan $true `
                     -DisableCatchupFullScan $true `
                     -ScanOnlyIfIdleEnabled $true `
                     -ScanAvgCPULoadFactor 20 `
                     -ErrorAction Stop
    Write-Host "[DEFENDER] Catch-up scans disabled, idle-only on, CPU scan cap set to 20%." -ForegroundColor Green
}
catch {
    Write-Warning "Defender preferences skipped or blocked by Tamper Protection: $($_.Exception.Message)"
}

foreach ($folder in $defenderExclusions) {
    if (Test-Path $folder) {
        try {
            Add-MpPreference -ExclusionPath $folder -ErrorAction Stop
            Write-Host "[EXCLUDED] Defender exclusion added: $folder" -ForegroundColor Green
        }
        catch {
            Write-Warning "Could not exclude $folder : $($_.Exception.Message)"
        }
    }
}

# OPTIONAL: Remove OneDrive auto-start (uncomment ONLY if you do not sync Desktop/Documents to OneDrive)
# Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "OneDrive" -ErrorAction SilentlyContinue

Write-Host "`nDone. Reboot your PC to apply all boot, service, and policy changes." -ForegroundColor Cyan