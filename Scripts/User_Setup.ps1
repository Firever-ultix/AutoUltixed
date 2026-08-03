# ==========================================
# PHASE 1: ENVIRONMENT & PRIVACY TELEMETRY OPTOUT
# Disables PowerShell telemetry and Windows Defender sample submission.
# ==========================================

[Environment]::SetEnvironmentVariable('POWERSHELL_TELEMETRY_OPTOUT', '1', 'Machine')
Set-MpPreference -SubmitSamplesConsent 2 -ErrorAction SilentlyContinue

# ==========================================
# PHASE 2: NETWORK TCP/IP OPTIMIZATION (NAGLE'S ALGORITHM)
# Disables Nagle's Algorithm (TcpAckFrequency & TCPNoDelay) on all active adapters
# to reduce network latency and packet queuing in multiplayer games.
# ==========================================

$adapters = Get-WmiObject Win32_NetworkAdapterConfiguration | Where-Object {$_.IPEnabled -eq $true}
foreach ($adapter in $adapters) {
    $path = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.SettingID)"
    if (-not (Test-Path $path)) { New-Item -Path $path -Force -ErrorAction SilentlyContinue | Out-Null }
    Set-ItemProperty -Path $path -Name "TcpAckFrequency" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
    Set-ItemProperty -Path $path -Name "TCPNoDelay" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
}

# ==========================================
# PHASE 3: POWER MANAGEMENT CONFIGURATION
# Disables hibernation and prevents the system/display from going to sleep automatically.
# ==========================================

powercfg.exe /hibernate off

powercfg.exe /change standby-timeout-ac 0
powercfg.exe /change standby-timeout-dc 0
powercfg.exe /change monitor-timeout-ac 60
powercfg.exe /change monitor-timeout-dc 60

# ==========================================
# PHASE 4: START MENU LAYOUT RESET
# Purges the bloated default Start Menu database and forces Explorer to generate
# a completely clean, empty layout upon the next shell restart.
# ==========================================

Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 1500

$startStatePath = "$env:LOCALAPPDATA\Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState"

if (Test-Path "$startStatePath\start.bin") { Remove-Item -Path "$startStatePath\start.bin" -Force -ErrorAction SilentlyContinue }
if (Test-Path "$startStatePath\start2.bin") { Remove-Item -Path "$startStatePath\start2.bin" -Force -ErrorAction SilentlyContinue }

Stop-Process -Name explorer -Force
Start-Sleep -Seconds 2

# ==========================================
# PHASE 5: COMPREHENSIVE ORPHANED FRAMEWORK GARBAGE COLLECTION
# Safely purges unused UWP frameworks from both the live user environment 
# and the provisioned image, strictly protecting core system dependencies.
# ==========================================

# Bulletproof whitelist of essential Windows runtime & UI libraries
$critical = "Microsoft.VCLibs|Microsoft.NET|Microsoft.UI.Xaml|Microsoft.WinJS|Microsoft.Services.Store|Microsoft.WindowsAppRuntime|Microsoft.WindowsAppSDK|Microsoft.Graphics.Canvas|Microsoft.DirectX|Microsoft.AIFabric|Microsoft.Windows.AugLoop"

# 1. (Live User Packages)
$installedFrameworks = Get-AppxPackage -AllUsers | Where-Object { $_.Name -match "Framework" }
foreach ($framework in $installedFrameworks) { 
    if ($framework.Name -notmatch $critical) { 
        Remove-AppxPackage -Package $framework.PackageFullName -AllUsers -ErrorAction SilentlyContinue
    } 
}

# 2. (Provisioned Image for future profiles)
$provisionedFrameworks = Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -match "Framework" }
foreach ($prov in $provisionedFrameworks) { 
    if ($prov.DisplayName -notmatch $critical) { 
        Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction SilentlyContinue
    } 
}

gpupdate /force
