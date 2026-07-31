# ==========================================
# PHASE 1: PRE-EMPTIVE ONEDRIVE NEUTRALIZATION as NT AUTHORITY\SYSTEM
# Mounts the Default User registry hive and removes the OneDrive setup trigger.
# This ensures OneDrive never installs for any new user profile.
# ==========================================

reg.exe load "hku\Default" "C:\Users\Default\NTUSER.DAT"
reg.exe delete "hku\Default\Software\Microsoft\Windows\CurrentVersion\Run" /v "OneDriveSetup" /f 2>$null
reg.exe unload "hku\Default"

# ==========================================
# PHASE 2: APPX PROVISIONING CLEANUP
# Removes pre-installed bloatware and sponsored apps directly from the Windows image.
# Excludes critical gaming dependencies (CallableUI/IdentityProvider) to prevent login loops.
# ==========================================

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
    "*McAfee*", "*Norton*", "*Lenovo*", "*Dell*", "*HP*"
)
foreach ($app in $appxToRemove) {
    Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like $app -and $_.DisplayName -notmatch "PeopleExperienceHost|XboxGameCallableUI|XboxIdentityProvider" } | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
}

# ==========================================
# PHASE 3: ORPHANED FRAMEWORK GARBAGE COLLECTION
# Scans and safely removes unused UWP frameworks left behind after bloatware removal,
# keeping critical system UI libraries intact.
# ==========================================

$critical = "Microsoft.VCLibs|Microsoft.NET.Native|Microsoft.UI.Xaml|Microsoft.WinJS|Microsoft.Services.Store|Microsoft.WindowsAppRuntime|Microsoft.AIFabric|Microsoft.Windows.AugLoop"
$provisioned = Get-AppxProvisionedPackage -Online
foreach ($prov in $provisioned) { 
    if ($prov.DisplayName -match "Framework" -and $prov.DisplayName -notmatch $critical) { 
        Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction SilentlyContinue
    } 
}

# ==========================================
# PHASE 4: FEATURES ON DEMAND (FOD) REMOVAL
# Uninstalls obsolete built-in Windows components (e.g., WordPad, VBScript, legacy IE).
# ==========================================

$capsWildcards = @(
"*Print.Fax.Scan*", "*App.StepsRecorder*", "*Media.WindowsMediaPlayer*",
"*MathRecognizer*", "*App.Support.QuickAssist*", "*Microsoft.Windows.WordPad*",
"*Hello.Face*", "*OneCoreUAP.OneSync*", "*Browser.InternetExplorer*",
"*Microsoft.Wallpapers.Extended*", "*VBSCRIPT*", "*Print.Management.Console*",
"*Language.Handwriting*", "*Language.Speech*", "*Wifi.Client*"
)
foreach ($capName in $capsWildcards) {
Get-WindowsCapability -Online | Where-Object { $_.Name -like $capName -and $_.State -eq 'Installed' } | ForEach-Object {
Remove-WindowsCapability -Online -Name $_.Name -ErrorAction SilentlyContinue
}
}

# ==========================================
# PHASE 5: KERNEL SERVICES CONFIGURATION
# Hard disables telemetry/bloatware (4) and sets gaming/media dependencies to Manual (3).
# ==========================================
# 1. Services to HARD DISABLE (Start = 4) - Telemetry, scanning, and unnecessary bloat
$servicesToDisable = @(
    # --- 1. Telemetry, Analytics & Deep System Tracking (SYSTEM-level required) ---
    "DPS",              # Diagnostic Policy Service (Requires SYSTEM privileges)
    "DiagTrack",        # Connected User Experiences and Telemetry (Requires SYSTEM privileges)
    "wuqisvc",          # Microsoft Usage and Quality Insights
    "InventorySvc",     # Hardware Compatibility Scanner
    "whesvc",           # Windows Health and Optimized Experiences
    "CDPSvc",           # Connected Devices Platform Service
    "lfsvc",            # Geolocation Service
    "SysMain",          # SuperFetch (Unnecessary for fast NVMe drives)
    "WSLService",       # Windows Subsystem for Linux
    "WSAIFabricSvc",    # Android Virtualization Service
    "PcaSvc",           # Program Compatibility Assistant
    "wermgr",
    "CscService",

    # --- 2. Printers & Fax ---
    "Spooler",
    "PrintNotify",
    "Fax",

    # --- 3. Remote Access, Biometrics & Registry ---
    "TermService",
    "RemoteRegistry",
    "WbioSrvc",

    # --- 4. Sensors & Tracking ---
    "SensorDataService",
    "SensorService",
    "SensrSvc",
    "TrkWks",

    # --- 5. Mobile, Telephony & Wireless ---
    "PhoneSvc",
    "icssvc",
    "WwanSvc",
    "SharedAccess"

    # --- 6. Edge Background Services ---
    "edgeupdate",
    "edgeupdatem",

    # --- 7. Search & Misc Bloatware ---
    "WSearch",
    "MapsBroker",
    "RetailDemo",
    "dmwappushservice",
)
foreach ($service in $servicesToDisable) {
$regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$service"
if (Test-Path $regPath) {
Set-ItemProperty -Path $regPath -Name "Start" -Value 4 -Type DWord -ErrorAction SilentlyContinue
}
}

# 2. Services to set to MANUAL (Start = 3) - Preserves Xbox Game Pass, Steam login & Webcam support
$servicesToManual = @(
    "XblAuthManager",       # Xbox Live Auth Manager
    "XblGameSave",          # Xbox Live Game Save
    "XboxNetApiSvc",        # Xbox Live Networking Service
    "XboxGipSvc",           # Xbox Accessory Management Service
    "FrameServer",          # Windows Camera Frame Server
    "FrameServerMonitor"    # Windows Camera Frame Server Monitor
)

foreach ($service in $servicesToManual) {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$service"
    if (Test-Path $regPath) {
        Set-ItemProperty -Path $regPath -Name "Start" -Value 3 -Type DWord -ErrorAction SilentlyContinue
    }
}

# ==========================================
# PHASE 6: SCHEDULED TASKS PACIFICATION
# Disables hidden diagnostic, telemetry, and background update tasks
# to prevent sudden I/O spikes and stuttering during gameplay.
# ==========================================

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