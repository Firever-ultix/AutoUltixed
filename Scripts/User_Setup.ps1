# ====================================================================
# PROJECT: AutoUltixed (Ultimate AutoUnattend for Gaming Machines)
# AUTHOR: Firever (https://github.com/Firever-ultix)
# FILE: User_Setup.ps1
# DESCRIPTION: I execute post-OOBE live desktop debloating, physical
#              Start Menu layout injection (start2.bin), FOD stripping,
#              CIM network latency tuning, and kernel service lockdown.
# ====================================================================

# ==========================================
# PHASE 0: UI NOTIFICATION (SPLASH SCREEN WITH PROGRESS)
# I create a TopMost .NET Windows Forms UI with a smooth progress bar
# and dynamic action labels after the OOBE animation finishes.
# ==========================================

# 1. Wait up to 10 seconds for FirstLogonAnim to spawn (if not skipped by fast NVMe)
$animWait = 0
while (-not (Get-Process -Name "FirstLogonAnim" -ErrorAction SilentlyContinue) -and ($animWait -lt 5)) {
    Start-Sleep -Seconds 1
    $animWait++
}

# 2. Wait until the OOBE screen ("Getting things ready for you") disappears
while (Get-Process -Name "FirstLogonAnim" -ErrorAction SilentlyContinue) {
    Start-Sleep -Seconds 2
}

# 3. Additional buffer to stabilize the desktop shell and taskbar icons
Start-Sleep -Seconds 3

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$splashForm = New-Object System.Windows.Forms.Form
$splashForm.Text = "AutoUltixed Deployment"
$splashForm.Size = New-Object System.Drawing.Size(550, 180)
$splashForm.StartPosition = "CenterScreen"
$splashForm.TopMost = $true
$splashForm.FormBorderStyle = "FixedDialog"
$splashForm.ControlBox = $false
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

# I update the UI thread continuously to prevent the window from freezing
function Update-Progress {
    param([int]$Percent, [string]$Message)
    $actionLabel.Text = $Message
    $progressBar.Value = $Percent
    [System.Windows.Forms.Application]::DoEvents()
}

# ==========================================
# PHASE 1 (OOBE): ONEDRIVE ASSASSINATION
# I remove the leftover per-user OneDrive autorun entry after destroying
# the binary installers in the Specialize phase.
# ==========================================
Write-Host "OneDrive installer destroyed preemptively in the Specialize phase."
Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "OneDriveSetup" -ErrorAction SilentlyContinue

# ==========================================
# PHASE 2: SCHEDULED TASKS PACIFICATION
# I disable hidden diagnostic, telemetry, and background update tasks
# to prevent sudden I/O spikes and frame-time stuttering during gameplay.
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
    Get-ScheduledTask | Where-Object TaskPath -like $taskPath | Disable-ScheduledTask -ErrorAction SilentlyContinue | Out-Null
}

# ==========================================
# PHASE 3: COMPREHENSIVE APPX BLOATWARE CLEANUP
# I strip pre-installed bloatware from the live user profile and the provisioned image
# while strictly protecting critical gaming login dependencies (CallableUI/IdentityProvider).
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
    "*WindowsAlarms*", "*SoundRecorder*", "*Client.WebExperience*", "*Xbox*", "*CrossDevice*",
    "*TikTok*", "*Instagram*", "*Facebook*", "*Twitter*", "*Netflix*", "*Spotify*", "*Disney*",
    "*McAfee*", "*Norton*", "*Lenovo*", "*Dell*", "*HP*", "*StickyNotes*"
)

$totalApps = $appxToRemove.Count
$currentIndex = 0

foreach ($app in $appxToRemove) {
    $currentIndex++
    # Smooth percentage calculation (from 20% to 60% of the progress bar)
    $percent = 20 + [int](($currentIndex / $totalApps) * 40)

    $appNameClean = $app -replace '\*', ''
    Update-Progress -Percent $percent -Message "Removing Bloatware ($currentIndex/$totalApps): $appNameClean"

    # 1. Current / All Users
    Get-AppxPackage -AllUsers | Where-Object { $_.Name -like $app -and $_.Name -notmatch "PeopleExperienceHost|XboxGameCallableUI|XboxIdentityProvider" } | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue

    # 2. Provisioned Image
    Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like $app -and $_.DisplayName -notmatch "PeopleExperienceHost|XboxGameCallableUI|XboxIdentityProvider" } | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
}

# ==========================================
# PHASE 4: ENVIRONMENT & PRIVACY TELEMETRY OPTOUT
# I disable PowerShell telemetry and Windows Defender automatic sample submission.
# ==========================================
[Environment]::SetEnvironmentVariable('POWERSHELL_TELEMETRY_OPTOUT', '1', 'Machine')
Set-MpPreference -SubmitSamplesConsent 2 -ErrorAction SilentlyContinue

# ==========================================
# PHASE 5: NETWORK TCP/IP & NDIS OPTIMIZATION (CIM / NAGLE'S ALGORITHM)
# I disable Nagle's Algorithm (TcpAckFrequency, TCPNoDelay, TcpDelAckTicks) and
# Receive Segment Coalescing (RSC) across all physical adapters via CIM so offline
# NICs during OOBE are already tuned before connecting to the network.
# ==========================================
Update-Progress -Percent 60 -Message "Phase 5: Optimizing TCP/IP network stack and NDIS..."

$physicalAdapters = Get-NetAdapter -Physical -ErrorAction SilentlyContinue
foreach ($adapter in $physicalAdapters) {
    $ifacePath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.InterfaceGuid)"
    if (-not (Test-Path $ifacePath)) {
        New-Item -Path $ifacePath -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Set-ItemProperty -Path $ifacePath -Name "TcpAckFrequency" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
    Set-ItemProperty -Path $ifacePath -Name "TCPNoDelay" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
    Set-ItemProperty -Path $ifacePath -Name "TcpDelAckTicks" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null

    # I disable hardware Receive Segment Coalescing (RSC) to prevent packet buffering jitter
    Disable-NetAdapterRsc -Name $adapter.Name -IPv4 -IPv6 -ErrorAction SilentlyContinue | Out-Null
}

# ==========================================
# PHASE 6: POWER MANAGEMENT CONFIGURATION
# I disable hibernation and prevent the system from going to sleep automatically.
# ==========================================
powercfg.exe /hibernate off
powercfg.exe /change standby-timeout-ac 0
powercfg.exe /change standby-timeout-dc 0
powercfg.exe /change monitor-timeout-ac 60
powercfg.exe /change monitor-timeout-dc 60

# ==========================================
# PHASE 7: NATIVE START MENU LAYOUT COMPILATION (24H2 / 25H2 / 26H2 SAFE)
# I spoof a temporary MDM Enrollment context required by StartTileData.dll,
# purge CloudStore caches, and invoke COM IApplicationActivationManager so Windows
# natively compiles a clean 3-icon start2.bin (Edge, Settings, File Explorer) on the fly
# without requiring any external binary files on the USB drive.
# ==========================================
Update-Progress -Percent 65 -Message "Phase 7: Compiling clean Start Menu layout..."

$pkgDir = Get-ChildItem -Path "$env:LOCALAPPDATA\Packages" -Filter "Microsoft.Windows.StartMenuExperienceHost_*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1

if ($null -ne $pkgDir) {
    $startStatePath   = Join-Path -Path $pkgDir.FullName -ChildPath "LocalState"
    $provGuid         = "B5292708-1619-419B-9923-E5D9F3925E71"
    $enrollmentPath   = "HKLM:\SOFTWARE\Microsoft\Enrollments\$provGuid"
    $providerPath     = "HKLM:\SOFTWARE\Microsoft\PolicyManager\Providers\$provGuid\default\Device\Start"
    $policyDevicePath = "HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start"
    $policyUserPath   = "HKCU:\Software\Microsoft\PolicyManager\current\user\Start"

    # Minimal 3-icon layout: Microsoft Edge, Windows Settings, File Explorer
    $cleanPinsJson = '{"pinnedList":[{"desktopAppId":"MSEdge"},{"packagedAppId":"windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel"},{"desktopAppId":"Microsoft.Windows.Explorer"}]}'
    $createdEnrollment = $false

    try {
        # 1. Disable ContentDeliveryManager OEM/Stub placeholder tile injection
        $cdmPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
        if (Test-Path $cdmPath) {
            foreach ($cdmName in @("OemPreInstalledAppsEnabled", "PreInstalledAppsEnabled", "PreInstalledAppsEverEnabled", "SilentInstalledAppsEnabled", "ContentDeliveryAllowed", "SubscribedContentEnabled")) {
                Set-ItemProperty -Path $cdmPath -Name $cdmName -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
            }
            if (Test-Path "$cdmPath\SuggestedApps") {
                Remove-Item -Path "$cdmPath\SuggestedApps" -Recurse -Force -ErrorAction SilentlyContinue
            }
        }

        # 2. Register temporary MDM Enrollment & Provider context required by 24H2/25H2/26H2 StartTileData.dll
        if (-not (Test-Path $enrollmentPath)) {
            New-Item -Path $enrollmentPath -Force -ErrorAction Stop | Out-Null
            $createdEnrollment = $true
        }
        Set-ItemProperty -Path $enrollmentPath -Name "EnrollmentState" -Value 1 -Type DWord -Force
        Set-ItemProperty -Path $enrollmentPath -Name "EnrollmentType" -Value 6 -Type DWord -Force
        Set-ItemProperty -Path $enrollmentPath -Name "IsFederated" -Value 0 -Type DWord -Force
        Set-ItemProperty -Path $enrollmentPath -Name "ProviderID" -Value "MS DM Server" -Type String -Force

        if (-not (Test-Path $providerPath)) {
            New-Item -Path $providerPath -Force -ErrorAction Stop | Out-Null
        }
        Set-ItemProperty -Path $providerPath -Name "ConfigureStartPins" -Value $cleanPinsJson -Type String -Force
        Set-ItemProperty -Path $providerPath -Name "ConfigureStartPins_LastWrite" -Value 1 -Type DWord -Force

        if (-not (Test-Path $policyDevicePath)) {
            New-Item -Path $policyDevicePath -Force -ErrorAction Stop | Out-Null
        }
        Set-ItemProperty -Path $policyDevicePath -Name "ConfigureStartPins" -Value $cleanPinsJson -Type String -Force
        Set-ItemProperty -Path $policyDevicePath -Name "ConfigureStartPins_ProviderSet" -Value 1 -Type DWord -Force
        Set-ItemProperty -Path $policyDevicePath -Name "ConfigureStartPins_WinningProvider" -Value $provGuid -Type String -Force

        # 3. Purge CloudStore & Start caches BEFORE stopping shell processes
        foreach ($csRoot in @(
            "HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current",
            "HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\Cache\DefaultAccount"
        )) {
            if (Test-Path $csRoot) {
                Get-ChildItem -Path $csRoot -Recurse -ErrorAction SilentlyContinue | Where-Object {
                    $_.PSChildName -match "start\.tilegrid|unifiedtile|start\.allapps|start\.properties|start2"
                } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
        }

        $startRegPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Start"
        if (Test-Path $startRegPath) {
            Remove-Item -Path $startRegPath -Recurse -Force -ErrorAction SilentlyContinue
        }

        # 4. Stop Explorer (unloads StartTileData.dll in-memory cache) and StartMenuExperienceHost, then wipe start*.bin
        Stop-Process -Name "StartMenuExperienceHost", "explorer" -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 300

        for ($attempt = 1; $attempt -le 6; $attempt++) {
            Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
            Get-ChildItem -Path $startStatePath -Filter "start*.bin*" -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
                Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
            }
            if (-not (Test-Path (Join-Path $startStatePath "start2.bin"))) { break }
            Start-Sleep -Milliseconds 50
        }

        # Restart Explorer so StartTileData.dll initializes fresh and reads the 3-pin MDM policy
        if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) {
            Start-Process "explorer.exe"
            Start-Sleep -Milliseconds 800
        }

        # 5. Trigger StartMenuExperienceHost respawn via COM IApplicationActivationManager so it compiles the 3-pin MDM layout
        try {
            if (-not ([System.Management.Automation.PSTypeName]'WinUltix.AppActivator').Type) {
                Add-Type -TypeDefinition @"
                using System;
                using System.Runtime.CompilerServices;
                using System.Runtime.InteropServices;
                namespace WinUltix {
                    [ComImport, Guid("2e941141-7f97-4756-ba1d-9decde894a3d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
                    public interface IApplicationActivationManager {
                        IntPtr ActivateApplication([In] String appUserModelId, [In] String arguments, [In] UInt32 options, [Out] out UInt32 processId);
                    }
                    [ComImport, Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")]
                    public class AppActivator : IApplicationActivationManager {
                        [MethodImpl(MethodImplOptions.InternalCall, MethodCodeType = MethodCodeType.Runtime)]
                        public extern IntPtr ActivateApplication([In] String appUserModelId, [In] String arguments, [In] UInt32 options, [Out] out UInt32 processId);
                    }
                }
"@ -ErrorAction Stop
            }
            $appActivator = New-Object WinUltix.AppActivator
            [uint32]$activatedPid = 0
            [void]$appActivator.ActivateApplication("Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy!App", $null, 0, [ref]$activatedPid)
            [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($appActivator)
        } catch {}

        # Wait up to 4 seconds for StartMenuExperienceHost to write the compiled start2.bin
        $compiledBinPath = Join-Path $startStatePath "start2.bin"
        $elapsed = 0
        while ($elapsed -lt 4000) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 250
            $elapsed += 250
            if (Test-Path -Path $compiledBinPath) {
                Start-Sleep -Milliseconds 800
                break
            }
        }

        # Record signature for WinUltix Pro Audit compatibility
        if (Test-Path -Path $compiledBinPath) {
            $newBinSize = (Get-Item -LiteralPath $compiledBinPath -Force).Length
            if (-not (Test-Path "HKCU:\Software\WinUltix")) { New-Item -Path "HKCU:\Software\WinUltix" -Force | Out-Null }
            Set-ItemProperty -Path "HKCU:\Software\WinUltix" -Name "StartMenuClearedSize" -Value $newBinSize -Type DWord -Force
        }
    } finally {
        # 6. Clean up all temporary MDM locks so the user can freely pin/unpin items afterwards
        foreach ($polPath in @($policyDevicePath, $policyUserPath)) {
            if (Test-Path -Path $polPath) {
                Remove-ItemProperty -Path $polPath -Name "ConfigureStartPins" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $polPath -Name "ConfigureStartPins_ProviderSet" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $polPath -Name "ConfigureStartPins_WinningProvider" -Force -ErrorAction SilentlyContinue
            }
        }
        if (Test-Path "HKLM:\SOFTWARE\Microsoft\PolicyManager\Providers\$provGuid") {
            Remove-Item -Path "HKLM:\SOFTWARE\Microsoft\PolicyManager\Providers\$provGuid" -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ($createdEnrollment -and (Test-Path $enrollmentPath)) {
            Remove-Item -Path $enrollmentPath -Recurse -Force -ErrorAction SilentlyContinue
        }
        Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
        if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) {
            Start-Process "explorer.exe"
        }
    }

    # 7. Provision Default User profile with LayoutModification.json and the freshly compiled native start2.bin
    $defaultShellPath = "$env:SystemDrive\Users\Default\AppData\Local\Microsoft\Windows\Shell"
    if (-not (Test-Path -Path $defaultShellPath)) {
        New-Item -Path $defaultShellPath -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    }
    $defaultJsonPath = Join-Path -Path $defaultShellPath -ChildPath "LayoutModification.json"
    Set-Content -Path $defaultJsonPath -Value $cleanPinsJson -Encoding UTF8 -Force -ErrorAction SilentlyContinue

    $defaultStartState = "$env:SystemDrive\Users\Default\AppData\Local\Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState"
    if (-not (Test-Path $defaultStartState)) {
        New-Item -Path $defaultStartState -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Remove-Item -Path "$defaultStartState\start*.bin*" -Force -ErrorAction SilentlyContinue
    if (Test-Path -Path (Join-Path $startStatePath "start2.bin")) {
        Copy-Item -Path (Join-Path $startStatePath "start2.bin") -Destination "$defaultStartState\start2.bin" -Force -ErrorAction SilentlyContinue
    }
}

# ==========================================
# PHASE 8: FEATURES ON DEMAND (FOD) REMOVAL
# I strictly preserve VBSCRIPT and WMIC to ensure hardware chipset installers
# (e.g., AMD Chipset Software) work without compatibility errors.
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
        Remove-WindowsCapability -Online -Name $cap.Name -ErrorAction SilentlyContinue | Out-Null
    }
}

# ==========================================
# PHASE 9: COMPREHENSIVE ORPHANED FRAMEWORK GARBAGE COLLECTION
# I purge unused UWP frameworks from both the live user environment and the
# provisioned image while strictly protecting essential runtime & UI libraries.
# ==========================================
Update-Progress -Percent 90 -Message "Phase 9: Comprehensive orphaned framework garbage collection..."

$critical = "Microsoft.VCLibs|Microsoft.NET|Microsoft.UI.Xaml|Microsoft.WinJS|Microsoft.Services.Store|Microsoft.WindowsAppRuntime|Microsoft.WindowsAppSDK|Microsoft.Graphics.Canvas|Microsoft.DirectX|Microsoft.AIFabric|Microsoft.Windows.AugLoop"

# 1. Live User Packages
$installedFrameworks = Get-AppxPackage -AllUsers | Where-Object { $_.Name -match "Framework" }
foreach ($framework in $installedFrameworks) {
    if ($framework.Name -notmatch $critical) {
        Remove-AppxPackage -Package $framework.PackageFullName -AllUsers -ErrorAction SilentlyContinue
    }
}

# 2. Provisioned Image for future profiles
$provisionedFrameworks = Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -match "Framework" }
foreach ($prov in $provisionedFrameworks) {
    if ($prov.DisplayName -notmatch $critical) {
        Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction SilentlyContinue | Out-Null
    }
}

# ==========================================
# PHASE X: WINULTIX PRIVACY & KERNEL SERVICES ENFORCEMENT
# ==========================================
Update-Progress -Percent 95 -Message "Phase X: Kernel services enforcement..."

$cdm = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
Remove-Item -Path "$cdm\Subscriptions" -Recurse -ErrorAction SilentlyContinue
Remove-Item -Path "$cdm\SuggestedApps" -Recurse -ErrorAction SilentlyContinue

function Set-RegKey {
    param([string]$Path, [string]$Name, $Value)
    if (!(Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Force -ErrorAction SilentlyContinue
}

# --- 1. Restore Windows Security Tray Icon after Explorer restart ---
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
Update-Progress -Percent 100 -Message "Optimization complete! Preparing to restart..."
Write-Host "Closing UI notification..."
$splashForm.Close()

$wshell = New-Object -ComObject Wscript.Shell
$wshell.Popup("AutoUltixed configuration completed successfully! Click OK to restart the workstation and apply settings.", 0, "AutoUltixed", 64)

Restart-Computer -Force