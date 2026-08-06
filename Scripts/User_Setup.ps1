# ==========================================
# PHASE 0: UI NOTIFICATION (SPLASH SCREEN WITH PROGRESS)
# Creates a window with a progress bar and current operation label
# ==========================================

# 1. Wait until the OOBE screen ("Getting things ready for you") disappears
while (Get-Process -Name "FirstLogonAnim" -ErrorAction SilentlyContinue) {
    Start-Sleep -Seconds 2
}
# Additional buffer to stabilize taskbar icons
Start-Sleep -Seconds 3

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$splashForm = New-Object System.Windows.Forms.Form
$splashForm.Text = "AutoUltixed Deployment"
$splashForm.Size = New-Object System.Drawing.Size(550, 180)
$splashForm.StartPosition = "CenterScreen"
$splashForm.TopMost = $true # Always on top
$splashForm.FormBorderStyle = "FixedDialog"
$splashForm.ControlBox = $false # No close button
$splashForm.ShowInTaskbar = $false

# Main Title
$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Text = "Advanced system optimization in progress..."
$titleLabel.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$titleLabel.Location = New-Object System.Drawing.Point(20, 20)
$titleLabel.AutoSize = $true

# Current Action Label
$actionLabel = New-Object System.Windows.Forms.Label
$actionLabel.Text = "Initializing environment..."
$actionLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10)
$actionLabel.Location = New-Object System.Drawing.Point(20, 55)
$actionLabel.Size = New-Object System.Drawing.Size(490, 25)

# Progress Bar
$progressBar = New-Object System.Windows.Forms.ProgressBar
$progressBar.Location = New-Object System.Drawing.Point(20, 85)
$progressBar.Size = New-Object System.Drawing.Size(490, 25)
$progressBar.Style = "Continuous"
$progressBar.Minimum = 0
$progressBar.Maximum = 100

$splashForm.Controls.Add($titleLabel)
$splashForm.Controls.Add($actionLabel)
$splashForm.Controls.Add($progressBar)

$splashForm.Show()
$splashForm.Refresh()

# UI Update Function - prevents the window from freezing
function Update-Progress {
    param([int]$Percent, [string]$Message)
    $actionLabel.Text = $Message
    $progressBar.Value = $Percent
    [System.Windows.Forms.Application]::DoEvents()
}

# ==========================================
# PHASE 1 (OOBE): ONEDRIVE ASSASSINATION
# ==========================================
Write-Host "OneDrive installer destroyed preemptively in the Specialize phase."
Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "OneDriveSetup" -ErrorAction SilentlyContinue

# ==========================================
# PHASE 2: SCHEDULED TASKS PACIFICATION
# Disables hidden diagnostic, telemetry, and background update tasks
# to prevent sudden I/O spikes and stuttering during gameplay.
# ==========================================
Update-Progress -Percent 10 -Message "Phase 2: Pacifying telemetry tasks..."

$tasksToDisable = @(
    "\Microsoft\Windows\Customer Experience Improvement Program\*",
    "\Microsoft\Windows\Diagnosis\*",
    "\Microsoft\Windows\Flighting\*",
    "\Microsoft\Windows\Feedback\*",
    "\Microsoft\Windows\PerformanceTrace\*",
    "\Microsoft\Windows\PI\*",
    "\Microsoft\Windows\Windows Error Reporting\*",
    "\Microsoft\Windows\Maintenance\WinSAT",
    "\Microsoft\XblGameSave\*"
)

foreach ($taskPath in $tasksToDisable) {
    Get-ScheduledTask | Where-Object TaskPath -like $taskPath | Disable-ScheduledTask -ErrorAction SilentlyContinue
}

# ==========================================
# PHASE 3: COMPREHENSIVE APPX BLOATWARE CLEANUP
# Removes pre-installed bloatware from the live user profile and the provisioned image.
# Excludes critical gaming dependencies (CallableUI/IdentityProvider).
# ==========================================
Update-Progress -Percent 20 -Message "Phase 3: Removing Bloatware (This will take a while, please wait)..."

$appxToRemove = @(
    "*3DBuilder*", "*3DViewer*", "*Bing*", "*BingNews*", "*BingWeather*", "*Clipchamp*",
    "*DevHome*", "*PowerAutomateDesktop*", "*Copilot*", "*Store.Engagement*", "*Edge.GameAssist*",
    "*Family*", "*FeedbackHub*", "*GetHelp*", "*windowscommunicationsapps*",
    "*WindowsMaps*", "*MixedReality*", "*ZuneVideo*", "*ZuneMusic*", "*Gaming*",
    "*MicrosoftOfficeHub*", "*OneDriveSync*", "*OneNote*", "*OutlookForWindows*",
    "*People*", "*Photos*", "*QuickAssist*", "*SkypeApp*", "*SolitaireCollection*",
    "*MSTeams*", "*MicrosoftTeams*", "*Getstarted*", "*Todos*", "*XboxApp*", "*XboxGamingOverlay*",
    "*XboxSpeechToTextOverlay*", "*YourPhone*", "*Cortana*",
    "*WindowsAlarms*", "*SoundRecorder*","*Client.WebExperience*", "*Xbox*", "*CrossDevice*",
    "*TikTok*", "*Instagram*", "*Facebook*", "*Twitter*", "*Netflix*", "*Spotify*", "*Disney*",
    "*McAfee*", "*Norton*", "*Lenovo*", "*Dell*", "*HP*", "*StickyNotes*"
)

$totalApps = $appxToRemove.Count
$currentIndex = 0

foreach ($app in $appxToRemove) {
    $currentIndex++
    # Smooth percentage calculation (e.g., from 20% to 60% of the progress bar)
    $percent = 20 + [int](($currentIndex / $totalApps) * 40)
    
    # Clean app name for display (remove asterisks)
    $appNameClean = $app -replace '\*', ''
    Update-Progress -Percent $percent -Message "Removing Bloatware ($currentIndex/$totalApps): $appNameClean"

    # 1. Current / All Users
    Get-AppxPackage -AllUsers | Where-Object { $_.Name -like $app -and $_.Name -notmatch "PeopleExperienceHost|XboxGameCallableUI|XboxIdentityProvider" } | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue

    # 2. Provisioned Image
    Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like $app -and $_.DisplayName -notmatch "PeopleExperienceHost|XboxGameCallableUI|XboxIdentityProvider" } | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
}

# ==========================================
# PHASE 4: ENVIRONMENT & PRIVACY TELEMETRY OPTOUT
# Disables PowerShell telemetry and Windows Defender sample submission.
# ==========================================

[Environment]::SetEnvironmentVariable('POWERSHELL_TELEMETRY_OPTOUT', '1', 'Machine')
Set-MpPreference -SubmitSamplesConsent 2 -ErrorAction SilentlyContinue

# ==========================================
# PHASE 5: NETWORK TCP/IP OPTIMIZATION (NAGLE'S ALGORITHM)
# Disables Nagle's Algorithm (TcpAckFrequency & TCPNoDelay) on all active adapters
# to reduce network latency and packet queuing in multiplayer games.
# ==========================================
Update-Progress -Percent 60 -Message "Phase 5: Optimizing TCP/IP network services..."

$adapters = Get-WmiObject Win32_NetworkAdapterConfiguration | Where-Object {$_.IPEnabled -eq $true}
foreach ($adapter in $adapters) {
    $path = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.SettingID)"
    if (-not (Test-Path $path)) { New-Item -Path $path -Force -ErrorAction SilentlyContinue | Out-Null }
    Set-ItemProperty -Path $path -Name "TcpAckFrequency" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
    Set-ItemProperty -Path $path -Name "TCPNoDelay" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
}

# ==========================================
# PHASE 6: POWER MANAGEMENT CONFIGURATION
# Disables hibernation and prevents the system/display from going to sleep automatically.
# ==========================================

powercfg.exe /hibernate off

powercfg.exe /change standby-timeout-ac 0
powercfg.exe /change standby-timeout-dc 0
powercfg.exe /change monitor-timeout-ac 60
powercfg.exe /change monitor-timeout-dc 60

# ==========================================
# PHASE 7: START MENU LAYOUT RESET
# Purges the bloated default Start Menu database and forces Explorer to generate
# a completely clean, empty layout upon the next shell restart.
# ==========================================
Update-Progress -Percent 65 -Message "Phase 7: Resetting Start Menu layout..."

Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 1500

$startStatePath = "$env:LOCALAPPDATA\Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState"

if (Test-Path "$startStatePath\start.bin") { Remove-Item -Path "$startStatePath\start.bin" -Force -ErrorAction SilentlyContinue }
if (Test-Path "$startStatePath\start2.bin") { Remove-Item -Path "$startStatePath\start2.bin" -Force -ErrorAction SilentlyContinue }

Stop-Process -Name explorer -Force
Start-Sleep -Seconds 2

# ==========================================
# PHASE 8: FEATURES ON DEMAND (FOD) REMOVAL
# ==========================================

$capsWildcards = @(
    "*Print.Fax.Scan*", "*App.StepsRecorder*", "*Media.WindowsMediaPlayer*",
    "*MathRecognizer*", "*App.Support.QuickAssist*", "*Microsoft.Windows.WordPad*",
    "*Hello.Face*", "*OneCoreUAP.OneSync*", "*Browser.InternetExplorer*",
    "*Microsoft.Wallpapers.Extended*", "*Print.Management.Console*",
    "*Language.Handwriting*", "*Language.Speech*", "*Wifi.Client*"
)

$totalFod = $capsWildcards.Count
$currentFod = 0

foreach ($capName in $capsWildcards) {
    $currentFod++
    
    # Scaling from 70% to 90% of the progress bar
    $percent = 70 + [int](($currentFod / $totalFod) * 20)
    
    $cleanName = $capName -replace '\*', ''
    Update-Progress -Percent $percent -Message "Removing FOD components ($currentFod/$totalFod): $cleanName"

    $capsToRemove = Get-WindowsCapability -Online | Where-Object { $_.Name -like $capName -and $_.State -eq 'Installed' }
    foreach ($cap in $capsToRemove) {
        Remove-WindowsCapability -Online -Name $cap.Name -ErrorAction SilentlyContinue
    }
}

# ==========================================
# PHASE 9: COMPREHENSIVE ORPHANED FRAMEWORK GARBAGE COLLECTION
# Safely purges unused UWP frameworks from both the live user environment 
# and the provisioned image, strictly protecting core system dependencies.
# ==========================================
Update-Progress -Percent 90 -Message "Phase 9: Comprehensive orphaned framework garbage collection..."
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

# ==========================================
# PHASE X: WINULTIX PRIVACY & KERNEL SERVICES ENFORCEMENT
# ==========================================
Update-Progress -Percent 95 -Message "Phase X: Kernel services enforcement..."
$cdm = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
Remove-Item -Path "$cdm\Subscriptions" -Recurse -ErrorAction SilentlyContinue
Remove-Item -Path "$cdm\SuggestedApps" -Recurse -ErrorAction SilentlyContinue

# Helper function for registry tweaks (creates path if it doesn't exist)
function Set-RegKey {
    param([string]$Path, [string]$Name, $Value)
    if (!(Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Force -ErrorAction SilentlyContinue
}

Write-Host "Restoring Windows Security Tray Icon..."
Set-RegKey "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" "SecurityHealth" "`"$env:SystemRoot\system32\SecurityHealthSystray.exe`""

# --- 2. Ultimate Services Enforcement (Beating Self-Healing OOBE) ---
Write-Host "Enforcing Kernel Services configuration..."
$servicesToDisable = @(
    "CDPSvc", "WbioSrvc", "DiagTrack", "wuqisvc", "InventorySvc", "whesvc", "lfsvc", "SysMain", 
    "WSLService", "WSAIFabricSvc", "PcaSvc", "wermgr", "CscService", "Spooler", 
    "PrintNotify", "Fax", "TermService", "RemoteRegistry", "SensorDataService", 
    "SensorService", "SensrSvc", "PhoneSvc", "icssvc", "WwanSvc", 
    "SharedAccess", "edgeupdate", "edgeupdatem", "WSearch", "MapsBroker", 
    "RetailDemo", "dmwappushservice"
)
foreach ($service in $servicesToDisable) {
    Set-RegKey "HKLM:\SYSTEM\CurrentControlSet\Services\$service" "Start" 4
}

$servicesToManual = @(
    "XblAuthManager", "XblGameSave", "XboxNetApiSvc", "XboxGipSvc", 
    "FrameServer", "FrameServerMonitor"
)
foreach ($service in $servicesToManual) {
    Set-RegKey "HKLM:\SYSTEM\CurrentControlSet\Services\$service" "Start" 3
}

# --- 3. Enforcing Fullscreen Optimizations (Bypass DWM/GPU reset) ---
Write-Host "Enforcing GameDVR & Fullscreen Optimizations..."
Set-RegKey "HKCU:\System\GameConfigStore" "GameDVR_Enabled" 0
Set-RegKey "HKCU:\System\GameConfigStore" "GameDVR_FSEBehavior" 2
Set-RegKey "HKCU:\System\GameConfigStore" "GameDVR_FSEBehaviorMode" 2

gpupdate /force


# ==========================================
# PHASE 11: COMPLETION AND REBOOT
# ==========================================
Write-Host "Closing UI notification..."
$splashForm.Close() # Kills our message window

# Triggering final, native notification requesting a reboot
$wshell = New-Object -ComObject Wscript.Shell
$wshell.Popup("AutoUltixed configuration completed successfully! Click OK to restart the workstation and apply settings.", 0, "AutoUltixed", 64)

Restart-Computer -Force