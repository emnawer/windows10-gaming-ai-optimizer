#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Reverts every service, task, policy, power plan, and Defender scan tweak made by
    Optimize-Win10-Gaming-AI.ps1 back to Windows 10 defaults.
#>

Write-Host "=== Windows 10 Rollback Script (v1.0) ===" -ForegroundColor Cyan

# OPTIONAL: Must match any custom paths added to Optimize-Win10-Gaming-AI.ps1
$defenderExclusions = @(
    # "C:\Games",
    # "D:\SteamLibrary",
    # "D:\AI-Models"
)

# 1. Restore standard Balanced power plan
try {
    powercfg /setactive "381b4222-f694-41f0-9685-ff5bb260df2e" | Out-Null
    Write-Host "[OK] Restored Balanced power plan." -ForegroundColor Green
}
catch {
    Write-Warning "Failed to restore Balanced power plan: $($_.Exception.Message)"
}

# 2. Restore exact Windows 10 startup types (verified against Win10-NextBoot-Services.csv)
$serviceRestoreMap = @{
    "DiagTrack"          = "Automatic"
    "dmwappushservice"   = "Manual"
    "MapsBroker"         = "Manual"
    "lfsvc"              = "Manual"
    "RetailDemo"         = "Manual"
    "WMPNetworkSvc"      = "Manual"
    "Fax"                = "Manual"
    "XblAuthManager"     = "Manual"
    "XblGameSave"        = "Manual"
    "XboxNetApiSvc"      = "Manual"
    "RemoteRegistry"     = "Disabled"
    "WSearch"            = "Automatic"
    "SysMain"            = "Automatic"
    "Spooler"            = "Automatic"
    "PrintNotify"        = "Manual"
    "TabletInputService" = "Manual"
    "wisvc"              = "Manual"
    "icssvc"             = "Manual"
    # New targets:
    "DPS"                = "Automatic"
    "WdiServiceHost"     = "Manual"
    "WdiSystemHost"      = "Manual"
    "CDPSvc"             = "Automatic"
    "TrkWks"             = "Automatic"
    "TapiSrv"            = "Manual"
}

foreach ($entry in $serviceRestoreMap.GetEnumerator()) {
    $svc = Get-Service -Name $entry.Key -ErrorAction SilentlyContinue
    if ($svc) {
        try {
            Set-Service -Name $entry.Key -StartupType $entry.Value -ErrorAction Stop
            if ($entry.Value -eq "Automatic") {
                Start-Service -Name $entry.Key -ErrorAction SilentlyContinue
            }
            Write-Host "[RESTORED -> $($entry.Value)] $($entry.Key)" -ForegroundColor Green
        }
        catch {
            Write-Warning "Failed to restore $($entry.Key): $($_.Exception.Message)"
        }
    }
}

# 3. Re-enable Scheduled Tasks
$tasksToEnable = @(
    @{ Path = "\Microsoft\Windows\Application Experience\"; Name = "Microsoft Compatibility Appraiser" },
    @{ Path = "\Microsoft\Windows\Application Experience\"; Name = "ProgramDataUpdater" },
    @{ Path = "\Microsoft\Windows\Customer Experience Improvement Program\"; Name = "Consolidator" },
    @{ Path = "\Microsoft\Windows\Customer Experience Improvement Program\"; Name = "UsbCeip" }
)

foreach ($t in $tasksToEnable) {
    try {
        Enable-ScheduledTask -TaskPath $t.Path -TaskName $t.Name -ErrorAction Stop | Out-Null
        Write-Host "[TASK ON]  $($t.Name)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Skipped task $($t.Name): $($_.Exception.Message)"
    }
}

# 4. Remove Registry policies
$regToRemove = @(
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "AllowTelemetry" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"; Name = "DODownloadMode" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "AllowCortana" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "DisableWebSearch" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "ConnectedSearchUseWeb" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "BingSearchEnabled" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "CortanaConsent" }
)

foreach ($r in $regToRemove) {
    if (Test-Path $r.Path) {
        Remove-ItemProperty -Path $r.Path -Name $r.Name -ErrorAction SilentlyContinue
        Write-Host "[REMOVED]  $($r.Name)" -ForegroundColor Green
    }
}

# 5. Restore Defender scan defaults & remove custom exclusions
try {
    Set-MpPreference -DisableCatchupQuickScan $false `
                     -DisableCatchupFullScan $false `
                     -ScanOnlyIfIdleEnabled $true `
                     -ScanAvgCPULoadFactor 50 `
                     -ErrorAction Stop
    Write-Host "[DEFENDER] Scan preferences restored to Windows defaults (50% cap)." -ForegroundColor Green
}
catch {
    Write-Warning "Defender preferences reset skipped: $($_.Exception.Message)"
}

foreach ($folder in $defenderExclusions) {
    Remove-MpPreference -ExclusionPath $folder -ErrorAction SilentlyContinue
}

Write-Host "`nRollback complete. Reboot your PC so all defaults take full effect." -ForegroundColor Cyan