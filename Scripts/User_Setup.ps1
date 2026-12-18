# ====================================================================
# PROJECT: AutoUltixed (Ultimate AutoUnattend for Gaming Machines)
# AUTHOR: Firever (https://github.com/Firever-ultix)
# VERSION: 2.0.0 (WinUltix v3.45 Parity)
# FILE: User_Setup.ps1
# DESCRIPTION: I execute post-OOBE universal LTI debloating, SFC-clean
#              OneDrive neutralization, native Start Menu compilation
#              (start2.bin), chassis-aware power/network baseline, and
#              zero-ghost-key service enforcement with full deployment logging.
# ====================================================================

# ==========================================
# PHASE 0: TELEMETRY LOGGING, RUNTIME HELPERS & SPLASH UI
# I initialize %SystemRoot%\Temp\AutoUltixed.log (UTF-8 No-BOM), wait for
# FirstLogonAnim to complete without leaking process handles, and build a
# TopMost WinForms splash screen protected by deterministic try/finally disposal.
# ==========================================
$script:Utf8NoBom  = New-Object System.Text.UTF8Encoding($false)
$script:LogPath    = Join-Path -Path $env:SystemRoot -ChildPath "Temp\AutoUltixed.log"
$script:FatalError = $false

function Write-DeployLog {
    param(
        [Parameter(Mandatory=$true)][string]$Message,
        [ValidateSet("INFO", "WARN", "ERROR")][string]$Level = "INFO"
    )
    $stamp = [System.DateTime]::Now.ToString("yyyy-MM-dd HH:mm:ss")
    $line  = "[$stamp] [$Level] $Message"
    try {
        [System.IO.File]::AppendAllText($script:LogPath, "$line`r`n", $script:Utf8NoBom)
    } catch {
        # Best-effort disk logging; do not abort deployment if Temp is temporarily unavailable
    }
    Write-Host $line
}

function Test-ProcessActive {
    param([Parameter(Mandatory=$true)][string]$Name)
    $procs = @(Get-Process -Name $Name -ErrorAction SilentlyContinue)
    $found = ($procs.Count -gt 0)
    foreach ($p in $procs) {
        if ($null -ne $p) { $p.Dispose() }
    }
    return $found
}

function Stop-ProcessSafe {
    param([Parameter(Mandatory=$true)][string[]]$Names)
    $killed = 0
    $procs  = @(Get-Process -Name $Names -ErrorAction SilentlyContinue)
    foreach ($p in $procs) {
        if ($null -eq $p) { continue }
        try {
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
            $killed++
        } finally {
            $p.Dispose()
        }
    }
    return $killed
}

$cvProps = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name "DisplayVersion", "CurrentBuild", "UBR" -ErrorAction SilentlyContinue
$osLabel = if ($null -ne $cvProps) { "$($cvProps.DisplayVersion) (Build $($cvProps.CurrentBuild).$($cvProps.UBR))" } else { "Unknown" }
Write-DeployLog -Message "=== AutoUltixed v2.0.0 Deployment Started | OS: $osLabel | Script: $PSCommandPath ==="

# 1. Wait up to 10 seconds for FirstLogonAnim to spawn (if not skipped by fast NVMe)
$animWait = 0
while (-not (Test-ProcessActive -Name "FirstLogonAnim") -and ($animWait -lt 10)) {
    Start-Sleep -Seconds 1
    $animWait++
}

# 2. Wait until the OOBE screen ("Getting things ready for you") disappears
while (Test-ProcessActive -Name "FirstLogonAnim") {
    Start-Sleep -Seconds 2
}

# 3. Additional buffer to stabilize the desktop shell and taskbar icons
Start-Sleep -Seconds 3

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$titleFont  = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$actionFont = New-Object System.Drawing.Font("Segoe UI", 10)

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
$titleLabel.Font = $titleFont
$titleLabel.Location = New-Object System.Drawing.Point(20, 20)
$titleLabel.AutoSize = $true

# Current Action Label
$actionLabel = New-Object System.Windows.Forms.Label
$actionLabel.Text = "Initializing environment..."
$actionLabel.Font = $actionFont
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

# I update the UI thread continuously with range clamping to prevent freezes or exceptions
function Update-Progress {
    param([int]$Percent, [string]$Message)
    if ($null -eq $splashForm -or $splashForm.IsDisposed) { return }
    $safePercent = [math]::Max(0, [math]::Min(100, $Percent))
    $actionLabel.Text = $Message
    $progressBar.Value = $safePercent
    [System.Windows.Forms.Application]::DoEvents()
}

try {

# ==========================================
# PHASE 1 (OOBE): SFC-CLEAN ONEDRIVE SAFETY NET
# Specialize already locked OneDrive GPO and stripped Default\NTUSER.DAT while
# leaving SystemRoot\OneDriveSetup.exe stubs dormant for 100% clean sfc /scannow.
# Here I sweep any residual tasks, active per-machine/per-user installs (only if
# OneDrive.exe actually exists), Run keys, Shell NameSpace CLSIDs, and zombie keys.
# ==========================================
Update-Progress -Percent 5 -Message "Phase 1: Verifying SFC-clean OneDrive neutralization..."

$odTasksRemoved = 0
foreach ($odTask in @(Get-ScheduledTask -TaskName "*OneDrive*" -ErrorAction SilentlyContinue)) {
    try {
        Stop-ScheduledTask -InputObject $odTask -ErrorAction SilentlyContinue | Out-Null
        Unregister-ScheduledTask -InputObject $odTask -Confirm:$false -ErrorAction Stop
        $odTasksRemoved++
    } catch {
        Write-DeployLog -Message "Phase 1: Failed to unregister task '$($odTask.TaskName)': $($_.Exception.Message)" -Level "WARN"
    }
}

$odInstallDirs = @(
    "$env:ProgramFiles\Microsoft OneDrive",
    "${env:ProgramFiles(x86)}\Microsoft OneDrive",
    "$env:LOCALAPPDATA\Microsoft\OneDrive"
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique

$odActiveExe = $false
foreach ($odDir in $odInstallDirs) {
    if ([System.IO.File]::Exists((Join-Path -Path $odDir -ChildPath "OneDrive.exe"))) {
        $odActiveExe = $true
        break
    }
}

# Only invoke OneDriveSetup.exe /uninstall if an active binary exists (avoids recreating HKCU\...\OneDrive\Accounts)
if ($odActiveExe) {
    Write-DeployLog -Message "Phase 1: Active OneDrive.exe detected; executing SFC-clean uninstall..."
    if ((Stop-ProcessSafe -Names @("OneDrive", "OneDriveSetup", "OneDriveStandaloneUpdater", "FileCoAuth")) -gt 0) {
        Start-Sleep -Milliseconds 500
    }

    $odSetupCandidates = [System.Collections.Generic.List[string]]::new()
    foreach ($odDir in $odInstallDirs) {
        if ([System.IO.Directory]::Exists($odDir)) {
            Get-ChildItem -LiteralPath $odDir -Filter "OneDriveSetup.exe" -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
                $odSetupCandidates.Add($_.FullName)
            }
        }
    }
    $odSetupCandidates.Add("$env:SystemRoot\SysWOW64\OneDriveSetup.exe")
    $odSetupCandidates.Add("$env:SystemRoot\System32\OneDriveSetup.exe")

    foreach ($setupExe in ($odSetupCandidates | Select-Object -Unique)) {
        if ([System.IO.File]::Exists($setupExe)) {
            foreach ($uninstArgs in @("/uninstall", "/uninstall /allusers")) {
                try {
                    $uProc = Start-Process -FilePath $setupExe -ArgumentList $uninstArgs -PassThru -ErrorAction Stop
                    try {
                        [void]$uProc.WaitForExit(30000)
                    } finally {
                        $uProc.Dispose()
                    }
                } catch {
                    Write-DeployLog -Message "Phase 1: OneDriveSetup ($uninstArgs) note: $($_.Exception.Message)" -Level "WARN"
                }
            }
            break
        }
    }

    [void](Stop-ProcessSafe -Names @("OneDrive", "OneDriveSetup", "OneDriveStandaloneUpdater", "FileCoAuth"))
    Start-Sleep -Milliseconds 300

    foreach ($remDir in @($odInstallDirs + @("$env:PROGRAMDATA\Microsoft OneDrive", "$env:SystemDrive\OneDriveTemp") | Select-Object -Unique)) {
        if (Test-Path -LiteralPath $remDir) {
            try {
                Remove-Item -LiteralPath $remDir -Recurse -Force -ErrorAction Stop
            } catch {
                Write-DeployLog -Message "Phase 1: Residual folder locked ($remDir): $($_.Exception.Message)" -Level "WARN"
            }
        }
    }
}

$odRunCleaned = 0
foreach ($runPath in @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
)) {
    if (-not (Test-Path -LiteralPath $runPath)) { continue }
    $rKey = Get-Item -LiteralPath $runPath -ErrorAction SilentlyContinue
    if ($null -eq $rKey) { continue }
    try {
        foreach ($valName in $rKey.GetValueNames()) {
            if ($valName -like "OneDrive*") {
                Remove-ItemProperty -LiteralPath $runPath -Name $valName -Force -ErrorAction Stop
                $odRunCleaned++
            }
        }
    } catch {
        Write-DeployLog -Message "Phase 1: Run key cleanup note at ${runPath}: $($_.Exception.Message)" -Level "WARN"
    } finally {
        $rKey.Dispose()
    }
}

$odNsGuids = @("{018D5C66-4533-4307-9B53-224DE2ED1FE6}", "{04271989-C4D2-430F-9D0E-2A48B44B1A5C}")
$odNsRoot  = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Desktop\NameSpace"
$odNsCleaned = 0
if (Test-Path -LiteralPath $odNsRoot) {
    foreach ($nsSub in @(Get-ChildItem -LiteralPath $odNsRoot -ErrorAction SilentlyContinue)) {
        $removeNs = $false
        $nsName   = ""
        try {
            $nsName = $nsSub.PSChildName
            $defVal = [string]$nsSub.GetValue("", "")
            if ($nsName -in $odNsGuids -or $defVal -match '(?i)OneDrive') {
                $removeNs = $true
            }
        } catch {
        } finally {
            $nsSub.Dispose()
        }
        if ($removeNs -and -not [string]::IsNullOrWhiteSpace($nsName)) {
            Remove-Item -LiteralPath "$odNsRoot\$nsName" -Recurse -Force -ErrorAction SilentlyContinue
            $odNsCleaned++
        }
    }
}

foreach ($zombieSub in @("SyncEngine", "Client_Policy", "Accounts")) {
    $zPath = "HKCU:\Software\Microsoft\OneDrive\$zombieSub"
    if (Test-Path -LiteralPath $zPath) {
        Remove-Item -LiteralPath $zPath -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-DeployLog -Message "Phase 1: OneDrive SFC-clean pass done | ActiveInstall=$odActiveExe, TasksRemoved=$odTasksRemoved, RunKeysCleaned=$odRunCleaned, NameSpaceCleaned=$odNsCleaned"

# ==========================================
# PHASE 2: SCHEDULED TASKS PACIFICATION
# I disable telemetry and diagnostic scheduled tasks in a single CIM pass
# while strictly preserving AppCompat shim maintenance (PcaPatchDbTask,
# SdbinstMergeDbTask), UEFI Secure Boot certificate updates, and XblGameSave.
# ==========================================
Update-Progress -Percent 10 -Message "Phase 2: Pacifying telemetry tasks..."

$taskBranchesToDisable = @(
    "\Microsoft\Windows\Application Experience\*",
    "\Microsoft\Windows\Autochk\*",
    "\Microsoft\Windows\Customer Experience Improvement Program\*",
    "\Microsoft\Windows\Diagnosis\*",
    "\Microsoft\Windows\DiskDiagnostic\*",
    "\Microsoft\Windows\Feedback\*",
    "\Microsoft\Windows\Flighting\*",
    "\Microsoft\Windows\PerformanceTrace\*",
    "\Microsoft\Windows\Windows Error Reporting\*"
)

# Target Sqm-Tasks explicitly instead of \Microsoft\Windows\PI\* to protect Secure-Boot-Update / SecureBootEncodeUEFI
$exactTasksToDisable = @(
    "\Microsoft\Windows\PI\Sqm-Tasks"
)

# Exclude core OS AppCompat Shim Database (sysmain.sdb) maintenance tasks (parity with WinUltix Z4_Services)
$protectedSdbTasks = '^(?i)(PcaPatchDbTask|SdbinstMergeDbTask)$'

$allTasks       = @(Get-ScheduledTask -ErrorAction SilentlyContinue)
$tasksDisabled  = 0
$tasksFailed    = 0
foreach ($task in $allTasks) {
    if ($task.State -eq 'Disabled') { continue }
    if ($task.TaskName -match $protectedSdbTasks) { continue }

    $fullTaskId = "$($task.TaskPath)$($task.TaskName)"
    $shouldDisable = $false

    foreach ($branch in $taskBranchesToDisable) {
        if ($task.TaskPath -like $branch) {
            $shouldDisable = $true
            break
        }
    }

    if (-not $shouldDisable -and $exactTasksToDisable -contains $fullTaskId) {
        $shouldDisable = $true
    }

    if ($shouldDisable) {
        if ($task.State -eq 'Running') {
            Stop-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction SilentlyContinue | Out-Null
        }
        try {
            Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
            $tasksDisabled++
        } catch {
            $tasksFailed++
            Write-DeployLog -Message "Phase 2: Failed to disable task '$fullTaskId': $($_.Exception.Message)" -Level "WARN"
        }
    }
}
Write-DeployLog -Message "Phase 2: Scheduled tasks pacified | Disabled=$tasksDisabled, Failed=$tasksFailed"

# ==========================================
# PHASE 3: UNIVERSAL APPX BLOATWARE & AI NEUTRALIZATION (24H2 / 25H2 / 26H2 SAFE)
# I lock Windows Recall and Copilot via GPO, query Provisioned and AllUsers snapshots
# once before iterating, deprovision base-image packages BEFORE removing live user
# installs, enforce Deprovisioned registry locks, and strictly preserve gaming, Store,
# WinGet, dual-CCD X3D Game Bar, Photos, Camera, and OEM fan/battery utilities.
# ==========================================
Update-Progress -Percent 20 -Message "Phase 3: Neutralizing AI policies and scanning Appx packages..."

function Resolve-AppxPackageFamilyName {
    param([AllowEmptyString()][string]$PackageName)
    if ([string]::IsNullOrWhiteSpace($PackageName)) { return "" }
    $pkgParts = $PackageName -split '_'
    if ($pkgParts.Count -ge 5 -and -not [string]::IsNullOrWhiteSpace($pkgParts[0]) -and -not [string]::IsNullOrWhiteSpace($pkgParts[-1])) {
        $baseName = ($pkgParts[0..($pkgParts.Count - 5)] -join '_')
        return "${baseName}_$($pkgParts[-1])"
    }
    return ""
}

function Set-AppxDeprovisionedLock {
    param([AllowEmptyString()][string]$PackageFamilyName)
    if ([string]::IsNullOrWhiteSpace($PackageFamilyName)) { return }
    $deprovPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\$PackageFamilyName"
    if (Test-Path -LiteralPath $deprovPath) { return }
    try {
        New-Item -Path $deprovPath -Force -ErrorAction Stop | Out-Null
    } catch {
        Write-DeployLog -Message "Phase 3: Deprovisioned lock skipped for ${PackageFamilyName}: $($_.Exception.Message)" -Level "WARN"
    }
}

# 1. Enforce Windows Recall & Copilot GPO locks across HKLM and HKCU (parity with WinUltix Z2_Bloatware)
foreach ($aiPolPath in @(
    "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI",
    "HKCU:\Software\Policies\Microsoft\Windows\WindowsAI"
)) {
    if (-not (Test-Path -LiteralPath $aiPolPath)) {
        New-Item -Path $aiPolPath -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Set-ItemProperty -LiteralPath $aiPolPath -Name "DisableAIDataAnalysis" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
    Set-ItemProperty -LiteralPath $aiPolPath -Name "TurnOffSavingSnapshots" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
}

foreach ($copilotPolPath in @(
    "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot",
    "HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot"
)) {
    if (-not (Test-Path -LiteralPath $copilotPolPath)) {
        New-Item -Path $copilotPolPath -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Set-ItemProperty -LiteralPath $copilotPolPath -Name "TurnOffWindowsCopilot" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
}

# 2. Terminate active target processes holding Appx file/manifest locks (never touch WinStore.App or GameBar)
if ((Stop-ProcessSafe -Names @("Widgets", "WidgetService", "Copilot", "aixhost", "msteams", "olk")) -gt 0) {
    Start-Sleep -Milliseconds 300
}

# 3. Ironclad anchored Appx whitelist (1:1 parity with WinUltix v3.45 Get-UltixProtectedAppxRegex)
$protectedAppxPatterns = @(
    # Core Shell, Explorer, Search & OS UI (24H2 / 25H2 / 26H2)
    'Microsoft\.Windows\.ShellExperienceHost$'
    'Microsoft\.Windows\.StartMenuExperienceHost$'
    'Microsoft\.Windows\.PeopleExperienceHost$'
    'Microsoft\.Windows\.Search$'
    'Microsoft\.Windows\.CloudExperienceHost$'
    'Microsoft\.Windows\.AssignedAccessLockApp$'
    'Microsoft\.Windows\.CapturePicker$'
    'Microsoft\.Windows\.XGpuEjectDialog$'
    'Microsoft\.Windows\.PinningConfirmationDialog$'
    'Microsoft\.Windows\.OOBENetworkCaptivePortal$'
    'Microsoft\.Windows\.OOBENetworkConnectionFlow$'
    'Microsoft\.Windows\.Apprep\.ChxApp$'
    'Microsoft\.Windows\.AugLoop'
    'MicrosoftWindows\.Client\.(?!WebExperience(?:$|\.))'
    'MicrosoftWindows\.UndockedDevKit$'
    'windows\.immersivecontrolpanel$'
    'Windows\.CBSPreview$'
    'Windows\.PrintDialog$'
    'Microsoft\.LanguageExperiencePack'

    # Authentication (WAM / MSA / Entra ID), Security & Lock Screen
    'Microsoft\.AAD\.BrokerPlugin$'
    'Microsoft\.AccountsControl$'
    'Microsoft\.AsyncTextService$'
    'Microsoft\.BioEnrollment$'
    'Microsoft\.CredDialogHost$'
    'Microsoft\.ECApp$'
    'Microsoft\.LockApp$'
    'Microsoft\.Win32WebViewHost$'
    'Microsoft\.(?:Windows\.)?SecHealthUI$'
    'Microsoft\.WindowsDefender'

    # Microsoft Store & WinGet Package Manager
    'Microsoft\.WindowsStore$'
    'Microsoft\.StorePurchaseApp$'
    'Microsoft\.DesktopAppInstaller$'
    'Microsoft\.Winget\.'
    'Microsoft\.WindowsPackageManager'
    'Microsoft\.Services\.Store\.'

    # Gaming Core Runtime & Graphics Mapping Layers (XboxGameOverlay != XboxGamingOverlay)
    'Microsoft\.GamingServices$'
    'Microsoft\.XboxGameCallableUI$'
    'Microsoft\.XboxIdentityProvider$'
    'Microsoft\.XboxGameOverlay$'
    'Microsoft\.DirectX'
    'Microsoft\.D3DMappingLayers$'

    # Shared Frameworks, WinUI 3 & Windows App SDK
    'Microsoft\.VCLibs\.'
    'Microsoft\.NET\.'
    'Microsoft\.UI\.Xaml'
    'Microsoft\.WinJS\.'
    'Microsoft\.Win(?:dows)?\.?AppRuntime'
    'Microsoft\.WindowsAppSDK'
    'Microsoft\.Graphics\.Canvas'
    'Microsoft\.AIFabric'
    'Microsoft\.ApplicationCompatibilityEnhancements$'

    # Core Inbox Utilities
    'Microsoft\.WindowsCalculator$'
    'Microsoft\.WindowsNotepad$'
    'Microsoft\.Paint$'
    'Microsoft\.WindowsTerminal(?:Preview)?$'
    'Microsoft\.ScreenSketch$'
    'Microsoft\.MicrosoftEdge\.Stable$'

    # Hardware & WIC Media Codecs (incl. JPEG-XL for Win11 24H2+)
    'Microsoft\.(?:HEIFImageExtension|HEVCVideoExtension|VP9VideoExtensions|WebMediaExtensions|WebpImageExtension|RawImageExtension|AV1VideoExtension|AVCEncoderVideoExtension|MPEG2VideoExtension|JPEG-XLImageExtension)'
)
$protectedAppxRegex = '^(?i)(?:' + ($protectedAppxPatterns -join '|') + ')'

# 4. Universal game-safe Appx removal catalog (1:1 parity with WinUltix Z2_Bloatware OptIn=$false targets)
# OptIn targets (XboxApp/GamingApp, XboxGamingOverlay, XboxSpeechToTextOverlay, Xbox.TCUI, WindowsCamera,
# Windows.Photos, Lenovo Vantage, My Dell) are intentionally preserved in LTI for post-install review in WinUltix.
$appxTargetsToRemove = @(
    # AI & Telemetry Companions
    "*Recall*", "*AIDataAnalysis*",
    "Microsoft.Copilot*", "Microsoft.Windows.Ai.Copilot*", "Microsoft.Windows.Copilot*",
    # Bing & Consumer News/Weather
    "Microsoft.BingSearch*", "Microsoft.BingNews*", "Microsoft.BingWeather*",
    "Microsoft.BingFinance", "Microsoft.BingSports", "Microsoft.BingFoodAndDrink",
    "Microsoft.BingTravel", "Microsoft.BingHealthAndFitness", "Microsoft.BingTranslator",
    # Productivity, Mail & Communication Bloat
    "Microsoft.Todos", "Microsoft.MicrosoftStickyNotes",
    "MSTeams", "MicrosoftTeams",
    "Microsoft.OutlookForWindows", "microsoft.windowscommunicationsapps",
    "Microsoft.MicrosoftOfficeHub", "Microsoft.Office.OneNote",
    "MicrosoftCorporationII.MicrosoftFamily", "Microsoft.ParentalControls*",
    "Clipchamp.Clipchamp", "Microsoft.Windows.DevHome*", "Microsoft.DevHome*",
    "Microsoft.PowerAutomateDesktop", "Microsoft.Edge.GameAssist",
    # Widgets, Feeds & Cross-Device
    "MicrosoftWindows.Client.WebExperience", "Microsoft.WidgetsPlatformRuntime",
    "Microsoft.StartExperiencesApp*",
    "MicrosoftWindows.CrossDevice", "Microsoft.CrossDevice*", "Microsoft.YourPhone",
    # Support, Legacy Media & Inbox Consumer Apps
    "MicrosoftCorporationII.QuickAssist", "Microsoft.WindowsFeedbackHub",
    "Microsoft.GetHelp", "Microsoft.Getstarted",
    "Microsoft.WindowsMaps", "Microsoft.WindowsAlarms", "Microsoft.WindowsSoundRecorder",
    "Microsoft.ZuneMusic", "Microsoft.ZuneVideo",
    "Microsoft.MicrosoftSolitaireCollection", "Microsoft.People", "Microsoft.SkypeApp",
    "Microsoft.549981C3F5F10*", "Microsoft.Windows.Cortana*",
    "Microsoft.MixedReality.Portal", "Microsoft.3DBuilder", "Microsoft.Microsoft3DViewer",
    "Microsoft.OneDriveSync",
    # Third-Party Casual Games
    "*CandyCrush*", "*BubbleWitch*", "*FarmHeroes*", "*MarchofEmpires*",
    "*Homescapes*", "*Township*", "A278AB0D.DisneyMagicKingdoms*",
    # Third-Party Social & Streaming Media (Publisher-Anchored)
    "BytedancePte.Ltd.TikTok*", "Facebook.Instagram*", "Facebook.Facebook*",
    "9E2F88E3.Twitter*", "7EE7776C.LinkedInforWindows*", "Microsoft.LinkedIn*",
    "Disney.37853FC22B2CE*", "4DF9E0F8.Netflix*", "SpotifyAB.SpotifyMusic*",
    "AmazonVideo.PrimeVideo*", "Amazon.com.Amazon*", "AmazonMobileLLC.AmazonAppstore*",
    "AmazonMobileLLC.AmazonMusic*",
    # OEM Trialware & Promo Stubs (Publisher-Anchored)
    "5A894077.McAfee*", "McAfeeWPSSubscription*", "McAfee.*",
    "SymantecCorporation.Norton*", "NortonLifeLock.*", "Norton.*",
    "E0469640.LenovoSmartCommunication*", "*LenovoID*", "*LenovoWelcome*",
    "*LenovoFirstRunExperience*", "*LenovoNow*", "*LenovoAppExplorer*",
    "DellInc.PartnerPromo*", "DellInc.DellCustomerConnect*", "DellInc.DellDigitalDelivery*",
    "DellInc.DellSupportAssistforPCs*", "Dell.SupportAssistforPCs*", "DellInc.DellProductRegistration*",
    "DellInc.DellCinemaGuide*", "DellInc.DellHelpSupport*", "ScreenovateTechnologies.DellMobileConnect*",
    "*HPSupportAssistant*", "*HPJumpStarts*", "*HPSystemInformation*",
    "AD2F1837.HPPrivacySettings*", "AD2F1837.HPQuickDrop*", "AD2F1837.HPWelcome*",
    "AD2F1837.HPDocumentation*", "AD2F1837.HPDesktopSupportUtilities*", "AD2F1837.HPPCHardwareDiagnosticsWindows*",
    "AD2F1837.HPEasyClean*", "AD2F1837.HPWorkWell*", "AD2F1837.HPInc.EnergyStar*",
    "AD2F1837.HPRegistration*", "AD2F1837.HPConnected*", "AD2F1837.HPNotifications*"
)

# 5. Single snapshot before iteration (eliminates 57x redundant DISM/Appx scans)
$provSnapshot = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object {
    -not [string]::IsNullOrWhiteSpace($_.DisplayName) -and $_.DisplayName -notmatch $protectedAppxRegex
})
$instSnapshot = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object {
    $_.IsFramework -eq $false -and $_.NonRemovable -eq $false -and
    -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Name -notmatch $protectedAppxRegex
})

$matchedProv = [System.Collections.Generic.List[object]]::new()
$seenProv    = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($prov in $provSnapshot) {
    if ([string]::IsNullOrWhiteSpace($prov.PackageName) -or $seenProv.Contains($prov.PackageName)) { continue }
    foreach ($pat in $appxTargetsToRemove) {
        if ($prov.DisplayName -like $pat) {
            $matchedProv.Add($prov)
            [void]$seenProv.Add($prov.PackageName)
            break
        }
    }
}

$matchedInst = [System.Collections.Generic.List[object]]::new()
$seenInst    = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($pkg in $instSnapshot) {
    if ([string]::IsNullOrWhiteSpace($pkg.PackageFullName) -or $seenInst.Contains($pkg.PackageFullName)) { continue }
    foreach ($pat in $appxTargetsToRemove) {
        if ($pkg.Name -like $pat) {
            $matchedInst.Add($pkg)
            [void]$seenInst.Add($pkg.PackageFullName)
            break
        }
    }
}

$totalOps    = $matchedProv.Count + $matchedInst.Count
$opIndex     = 0
$provRemoved = 0
$provFailed  = 0
$instRemoved = 0
$instFailed  = 0

# 6. Remove Provisioned packages FIRST so DISM reads intact staged manifests (prevents 0x80070002/03 orphans)
foreach ($prov in $matchedProv) {
    $opIndex++
    $percent = if ($totalOps -gt 0) { 20 + [int](($opIndex / $totalOps) * 37) } else { 57 }
    Update-Progress -Percent $percent -Message "Deprovisioning ($opIndex/$totalOps): $($prov.DisplayName)"

    $provPfn = Resolve-AppxPackageFamilyName -PackageName $prov.PackageName
    try {
        Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
        $provRemoved++
    } catch {
        $provFailed++
        Write-DeployLog -Message "Phase 3: Deprovision note for $($prov.DisplayName): $($_.Exception.Message)" -Level "WARN"
    } finally {
        Set-AppxDeprovisionedLock -PackageFamilyName $provPfn
    }
}

# 7. Remove Installed packages SECOND (AllUsers with explicit CurrentUser fallback + Deprovisioned lock)
foreach ($pkg in $matchedInst) {
    $opIndex++
    $percent = if ($totalOps -gt 0) { 20 + [int](($opIndex / $totalOps) * 37) } else { 57 }
    Update-Progress -Percent $percent -Message "Removing Appx ($opIndex/$totalOps): $($pkg.Name)"

    $removed = $false
    try {
        Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
        $removed = $true
    } catch {
        try {
            Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
            $removed = $true
        } catch {
            $instFailed++
            Write-DeployLog -Message "Phase 3: Appx removal skipped for $($pkg.Name): $($_.Exception.Message)" -Level "WARN"
        }
    }
    if ($removed) {
        $instRemoved++
        Set-AppxDeprovisionedLock -PackageFamilyName $pkg.PackageFamilyName
    }
}

# 8. Conditionally disable and strip Windows Recall CBS Optional Feature (if present and enabled)
$recallState   = "Absent"
$recallFeature = Get-WindowsOptionalFeature -Online -FeatureName "Recall" -ErrorAction SilentlyContinue
if ($null -ne $recallFeature) {
    $recallState = [string]$recallFeature.State
    if ($recallFeature.State -eq 'Enabled' -or $recallFeature.State -eq 'EnablePending') {
        Update-Progress -Percent 58 -Message "Phase 3: Removing Windows Recall CBS payload..."
        try {
            Disable-WindowsOptionalFeature -Online -FeatureName "Recall" -Remove -NoRestart -ErrorAction Stop | Out-Null
            $recallState = "DisabledWithPayloadRemoved"
        } catch {
            try {
                Disable-WindowsOptionalFeature -Online -FeatureName "Recall" -NoRestart -ErrorAction Stop | Out-Null
                $recallState = "Disabled"
            } catch {
                Write-DeployLog -Message "Phase 3: Recall CBS disable failed: $($_.Exception.Message)" -Level "WARN"
            }
        }
    }
}
Write-DeployLog -Message "Phase 3: Appx & AI done | Provisioned=$provRemoved/$($matchedProv.Count) (Failed=$provFailed), Installed=$instRemoved/$($matchedInst.Count) (Failed=$instFailed), RecallCBS=$recallState"

# ==========================================
# PHASE 4: ENVIRONMENT & PRIVACY TELEMETRY OPTOUT
# I disable PowerShell telemetry and Windows Defender automatic sample submission.
# ==========================================
[Environment]::SetEnvironmentVariable('POWERSHELL_TELEMETRY_OPTOUT', '1', 'Machine')
try {
    Set-MpPreference -SubmitSamplesConsent 2 -ErrorAction Stop
    Write-DeployLog -Message "Phase 4: Telemetry opt-out and Defender SubmitSamplesConsent=2 applied."
} catch {
    Write-DeployLog -Message "Phase 4: Set-MpPreference skipped: $($_.Exception.Message)" -Level "WARN"
}

# ==========================================
# PHASE 5: GLOBAL TCP OFFLOAD, LIGHTWEIGHT NAGLE & KERNEL TIMER BASELINE
# I enforce driver-resilient global TCP offloads (RSS Enabled, RSC Disabled),
# apply lightweight Nagle's Algorithm tuning (TcpAckFrequency=1, TCPNoDelay=1)
# to present physical NICs (parity with WinUltix Z7C_BusNetwork), and enable
# GlobalTimerResolutionRequests=1 (parity with WinUltix Z7_Hardware).
# Full per-NIC NDIS, LSO/CSO, WDF/PnP power, and MSI/IRQ tuning remain in WinUltix.
# ==========================================
Update-Progress -Percent 60 -Message "Phase 5: Configuring global TCP offload, Nagle and kernel timer..."

try {
    Set-NetOffloadGlobalSetting -ReceiveSideScaling Enabled -ErrorAction Stop | Out-Null
} catch {
    Write-DeployLog -Message "Phase 5: Global TCP RSS enforcement skipped: $($_.Exception.Message)" -Level "WARN"
}

try {
    Set-NetOffloadGlobalSetting -ReceiveSegmentCoalescing Disabled -ErrorAction Stop | Out-Null
} catch {
    Write-DeployLog -Message "Phase 5: Global TCP RSC disable skipped: $($_.Exception.Message)" -Level "WARN"
}

$physicalAdapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
$tunedAdapters    = 0
foreach ($adapter in $physicalAdapters) {
    if ([string]::IsNullOrWhiteSpace($adapter.InterfaceGuid)) { continue }
    $ifacePath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.InterfaceGuid)"
    try {
        if (-not (Test-Path -LiteralPath $ifacePath)) {
            New-Item -Path $ifacePath -Force -ErrorAction Stop | Out-Null
        }
        Set-ItemProperty -LiteralPath $ifacePath -Name "TcpAckFrequency" -Value 1 -Type DWord -Force -ErrorAction Stop | Out-Null
        Set-ItemProperty -LiteralPath $ifacePath -Name "TCPNoDelay" -Value 1 -Type DWord -Force -ErrorAction Stop | Out-Null
        $tunedAdapters++
    } catch {
        Write-DeployLog -Message "Phase 5: Nagle write failed for $($adapter.Name): $($_.Exception.Message)" -Level "WARN"
    }
}

# Restore global timer resolution propagation in Windows 11 (zero idle battery penalty; activates after Phase 11 reboot)
$kernelTimerPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel"
try {
    if (-not (Test-Path -LiteralPath $kernelTimerPath)) {
        New-Item -Path $kernelTimerPath -Force -ErrorAction Stop | Out-Null
    }
    Set-ItemProperty -LiteralPath $kernelTimerPath -Name "GlobalTimerResolutionRequests" -Value 1 -Type DWord -Force -ErrorAction Stop | Out-Null
} catch {
    Write-DeployLog -Message "Phase 5: GlobalTimerResolutionRequests write failed: $($_.Exception.Message)" -Level "WARN"
}
Write-DeployLog -Message "Phase 5: Network & Timer baseline done | PhysicalNICsTuned=$tunedAdapters/$($physicalAdapters.Count)"

# ==========================================
# PHASE 6: CHASSIS-AWARE POWER & DISPLAY BASELINE (DESKTOP + LAPTOP SAFE)
# I detect battery presence via WinForms SystemInformation (zero-WMI) to keep
# hibernation safe on laptops/UPS units while removing hiberfil.sys on desktops.
# AC profiles disable sleep, HDD spin-down, and USB Selective Suspend; DC profiles
# keep battery-safe timeouts; CABC/OLED adaptive dimming is disabled universally.
# Heavy bus locks (PCIe ASPM, StorNVMe APST, S0 override) remain in WinUltix.
# ==========================================
Update-Progress -Percent 63 -Message "Phase 6: Configuring chassis-aware power and display baseline..."

$script:PowerCfgFailures = 0
function Invoke-PowerCfgSafe {
    param([Parameter(Mandatory=$true)][string[]]$Arguments)
    & powercfg.exe @Arguments 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        $script:PowerCfgFailures++
        Write-DeployLog -Message "Phase 6: powercfg.exe exited with code $LASTEXITCODE ($($Arguments -join ' '))" -Level "WARN"
    }
}

$battStatus         = [System.Windows.Forms.SystemInformation]::PowerStatus.BatteryChargeStatus
$isDesktopNoBattery = ($battStatus -eq [System.Windows.Forms.BatteryChargeStatus]::NoSystemBattery)
$chassisMode        = if ($isDesktopNoBattery) { "Desktop (NoBattery)" } else { "Battery/UPS ($battStatus)" }

if ($isDesktopNoBattery) {
    Invoke-PowerCfgSafe -Arguments @("/hibernate", "off")
} else {
    # Preserve hibernation for Critical Battery failsafe on laptops/UPS; disable Fast Startup only
    $powerMgrPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power"
    if (-not (Test-Path -LiteralPath $powerMgrPath)) {
        New-Item -Path $powerMgrPath -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Set-ItemProperty -LiteralPath $powerMgrPath -Name "HiberbootEnabled" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null
}

# Standby / Sleep Timeout (SUB_SLEEP -> STANDBYIDLE: AC = Never, DC = 15 min)
Invoke-PowerCfgSafe -Arguments @("/setacvalueindex", "SCHEME_CURRENT", "238c9fa8-0aad-41ed-83f4-97be242c8f20", "29f6c1db-86da-48c5-9fdb-f2b67b1f44da", "0")
Invoke-PowerCfgSafe -Arguments @("/setdcvalueindex", "SCHEME_CURRENT", "238c9fa8-0aad-41ed-83f4-97be242c8f20", "29f6c1db-86da-48c5-9fdb-f2b67b1f44da", "900")

# Display Turn-Off Timeout (SUB_VIDEO -> VIDEOIDLE: AC = 30 min, DC = 10 min)
Invoke-PowerCfgSafe -Arguments @("/setacvalueindex", "SCHEME_CURRENT", "7516b95f-f776-4464-8c53-06167f40cc99", "3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e", "1800")
Invoke-PowerCfgSafe -Arguments @("/setdcvalueindex", "SCHEME_CURRENT", "7516b95f-f776-4464-8c53-06167f40cc99", "3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e", "600")

# HDD / SATA Spin-Down Timeout (SUB_DISK -> DISKIDLE: AC = Never, DC untouched)
Invoke-PowerCfgSafe -Arguments @("/setacvalueindex", "SCHEME_CURRENT", "0012ee47-9041-4b5d-9b77-535fba8b1442", "6738e2c4-e8a5-4a42-b16a-e040e769756e", "0")

# USB Selective Suspend (SUB_USB -> USBSELECTIVESUSPEND: AC = Disabled for DACs/VR/8K dongles, DC untouched)
Invoke-PowerCfgSafe -Arguments @("/setacvalueindex", "SCHEME_CURRENT", "2a737441-1930-4402-8d77-b2bebba308a3", "48e6b7a6-50f5-4782-a5d4-53bb8f07e226", "0")

# Display Content Adaptive Brightness Control (CABC / OLED Auto-Dimming: Disabled AC/DC + GraphicsDrivers key)
Invoke-PowerCfgSafe -Arguments @("/setacvalueindex", "SCHEME_CURRENT", "7516b95f-f776-4464-8c53-06167f40cc99", "aded5e82-b909-4619-9949-f5d71dac0bcb", "0")
Invoke-PowerCfgSafe -Arguments @("/setdcvalueindex", "SCHEME_CURRENT", "7516b95f-f776-4464-8c53-06167f40cc99", "aded5e82-b909-4619-9949-f5d71dac0bcb", "0")
$gfxDriversPath = "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers"
if (-not (Test-Path -LiteralPath $gfxDriversPath)) {
    New-Item -Path $gfxDriversPath -Force -ErrorAction SilentlyContinue | Out-Null
}
Set-ItemProperty -LiteralPath $gfxDriversPath -Name "DisableCABC" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue | Out-Null

# Commit updated indices to the active power scheme immediately
Invoke-PowerCfgSafe -Arguments @("/setactive", "SCHEME_CURRENT")
Write-DeployLog -Message "Phase 6: Power & Display baseline done | Chassis=$chassisMode, PowerCfgWarnings=$script:PowerCfgFailures"

# ==========================================
# PHASE 7: NATIVE START MENU LAYOUT COMPILATION (24H2 / 25H2 / 26H2 SAFE)
# I enforce WinUltix v3.45 Z3_Registry parity: disable Recommended/Recent sections,
# purge Jump Lists and CloudStore caches, spoof a temporary MDM Enrollment context,
# evacuate locked start*.bin handles via %TEMP%, invoke COM IApplicationActivationManager
# with deterministic FinalReleaseComObject cleanup, validate compiled start2.bin size
# (> 1024 B), strip all MDM locks (incl. legacy paths), and provision Default User with
# LayoutModification.json only (no copied binary start2.bin).
# ==========================================
Update-Progress -Percent 65 -Message "Phase 7: Compiling clean Start Menu layout..."

$pkgDir = Get-ChildItem -Path "$env:LOCALAPPDATA\Packages" -Filter "Microsoft.Windows.StartMenuExperienceHost_*" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1

if ($null -ne $pkgDir) {
    $startStatePath       = Join-Path -Path $pkgDir.FullName -ChildPath "LocalState"
    $provGuid             = "B5292708-1619-419B-9923-E5D9F3925E71"
    $enrollmentPath       = "HKLM:\SOFTWARE\Microsoft\Enrollments\$provGuid"
    $providerPath         = "HKLM:\SOFTWARE\Microsoft\PolicyManager\Providers\$provGuid\default\Device\Start"
    $policyDevicePath     = "HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start"
    $policyLegacyPath     = "HKLM:\SOFTWARE\Microsoft\PolicyManager\device\Start"
    $policyUserPath       = "HKCU:\Software\Microsoft\Windows\CurrentVersion\PolicyManager\current\user\Start"
    $policyUserLegacyPath = "HKCU:\Software\Microsoft\PolicyManager\current\user\Start"

    # Minimal 3-icon layout: Microsoft Edge, Windows Settings, File Explorer
    $cleanPinsJson       = '{"pinnedList":[{"desktopAppId":"MSEdge"},{"packagedAppId":"windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel"},{"desktopAppId":"Microsoft.Windows.Explorer"}]}'
    $hadEnrollmentBefore = (Test-Path -LiteralPath $enrollmentPath)

    try {
        # 1. Disable ContentDeliveryManager, Recent/Recommended Start sections & purge Jump Lists
        $cdmPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
        if (Test-Path -LiteralPath $cdmPath) {
            foreach ($cdmName in @("OemPreInstalledAppsEnabled", "PreInstalledAppsEnabled", "PreInstalledAppsEverEnabled", "SilentInstalledAppsEnabled", "ContentDeliveryAllowed", "SubscribedContentEnabled")) {
                Set-ItemProperty -LiteralPath $cdmPath -Name $cdmName -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
            }
            if (Test-Path -LiteralPath "$cdmPath\SuggestedApps") {
                Remove-Item -LiteralPath "$cdmPath\SuggestedApps" -Recurse -Force -ErrorAction SilentlyContinue
            }
        }

        $advPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        if (Test-Path -LiteralPath $advPath) {
            Set-ItemProperty -LiteralPath $advPath -Name "Start_TrackDocs" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -LiteralPath $advPath -Name "Start_TrackProgs" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -LiteralPath $advPath -Name "Start_IrisRecommendations" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -LiteralPath $advPath -Name "Start_AccountNotifications" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -LiteralPath $advPath -Name "Start_Layout" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
        }

        $expPolPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer"
        if (-not (Test-Path -LiteralPath $expPolPath)) {
            New-Item -Path $expPolPath -Force -ErrorAction SilentlyContinue | Out-Null
        }
        Set-ItemProperty -LiteralPath $expPolPath -Name "HideRecommendedSection" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -LiteralPath $expPolPath -Name "NoRecentDocsHistory" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue

        $recentDir = "$env:APPDATA\Microsoft\Windows\Recent"
        foreach ($dirPath in @($recentDir, (Join-Path -Path $recentDir -ChildPath "AutomaticDestinations"))) {
            if (-not (Test-Path -LiteralPath $dirPath)) { continue }
            foreach ($fileItem in @(Get-ChildItem -LiteralPath $dirPath -File -Force -ErrorAction SilentlyContinue)) {
                try {
                    Remove-Item -LiteralPath $fileItem.FullName -Force -ErrorAction Stop
                } catch {
                    Write-DeployLog -Message "Phase 7: Recent/JumpList file locked: $($fileItem.Name)" -Level "WARN"
                }
            }
        }

        # 2. Register temporary MDM Enrollment & Provider context required by 24H2/25H2/26H2 StartTileData.dll
        if (-not (Test-Path -LiteralPath $enrollmentPath)) {
            New-Item -Path $enrollmentPath -Force -ErrorAction Stop | Out-Null
        }
        Set-ItemProperty -LiteralPath $enrollmentPath -Name "EnrollmentState" -Value 1 -Type DWord -Force -ErrorAction Stop
        Set-ItemProperty -LiteralPath $enrollmentPath -Name "EnrollmentType" -Value 6 -Type DWord -Force -ErrorAction Stop
        Set-ItemProperty -LiteralPath $enrollmentPath -Name "IsFederated" -Value 0 -Type DWord -Force -ErrorAction Stop
        Set-ItemProperty -LiteralPath $enrollmentPath -Name "ProviderID" -Value "MS DM Server" -Type String -Force -ErrorAction Stop

        if (-not (Test-Path -LiteralPath $providerPath)) {
            New-Item -Path $providerPath -Force -ErrorAction Stop | Out-Null
        }
        Set-ItemProperty -LiteralPath $providerPath -Name "ConfigureStartPins" -Value $cleanPinsJson -Type String -Force -ErrorAction Stop
        Set-ItemProperty -LiteralPath $providerPath -Name "ConfigureStartPins_LastWrite" -Value 1 -Type DWord -Force -ErrorAction Stop

        if (-not (Test-Path -LiteralPath $policyDevicePath)) {
            New-Item -Path $policyDevicePath -Force -ErrorAction Stop | Out-Null
        }
        Set-ItemProperty -LiteralPath $policyDevicePath -Name "ConfigureStartPins" -Value $cleanPinsJson -Type String -Force -ErrorAction Stop
        Set-ItemProperty -LiteralPath $policyDevicePath -Name "ConfigureStartPins_ProviderSet" -Value 1 -Type DWord -Force -ErrorAction Stop
        Set-ItemProperty -LiteralPath $policyDevicePath -Name "ConfigureStartPins_WinningProvider" -Value $provGuid -Type String -Force -ErrorAction Stop

        # 3. Purge CloudStore & Start caches BEFORE stopping shell processes
        foreach ($csRoot in @(
            "HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current",
            "HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\Cache\DefaultAccount"
        )) {
            if (Test-Path -LiteralPath $csRoot) {
                Get-ChildItem -LiteralPath $csRoot -Recurse -ErrorAction SilentlyContinue | Where-Object {
                    $_.PSChildName -match "start\.tilegrid|unifiedtile|start\.allapps|start\.properties|start2"
                } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
        }

        $startRegPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Start"
        if (Test-Path -LiteralPath $startRegPath) {
            Remove-Item -LiteralPath $startRegPath -Recurse -Force -ErrorAction SilentlyContinue
        }
        # Re-apply Classic Alphabetical List View (25H2/26H2) after purging Start key
        New-Item -Path $startRegPath -Force -ErrorAction SilentlyContinue | Out-Null
        Set-ItemProperty -LiteralPath $startRegPath -Name "AllAppsViewMode" -Value 2 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -LiteralPath $startRegPath -Name "ShowRecentList" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -LiteralPath $startRegPath -Name "ShowFrequentList" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue

        # 4. Stop Explorer, ShellExperienceHost & StartMenuExperienceHost, then wipe/evacuate start*.bin*
        Stop-Process -Name "StartMenuExperienceHost", "ShellExperienceHost", "explorer" -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 300
        Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue

        for ($attempt = 1; $attempt -le 6; $attempt++) {
            Stop-Process -Name "StartMenuExperienceHost" -Force -ErrorAction SilentlyContinue
            Get-ChildItem -LiteralPath $startStatePath -Filter "start*.bin*" -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
                $binFull = $_.FullName
                try {
                    $_.Attributes = 'Normal'
                    Remove-Item -LiteralPath $binFull -Force -ErrorAction Stop
                } catch {
                    $trashBin = Join-Path -Path $env:TEMP -ChildPath "AutoUltixed_StartBin_$([guid]::NewGuid().ToString('N')).tmp"
                    try {
                        Move-Item -LiteralPath $binFull -Destination $trashBin -Force -ErrorAction Stop
                    } catch {
                        # Retry on next pass if handle blocks rename
                    }
                }
            }
            if (-not (Test-Path -LiteralPath (Join-Path -Path $startStatePath -ChildPath "start2.bin"))) { break }
            Start-Sleep -Milliseconds 60
        }

        # Best-effort cleanup of evacuated temp start*.bin files from %TEMP%
        foreach ($tmpFile in @(Get-ChildItem -LiteralPath $env:TEMP -Filter "AutoUltixed_StartBin_*.tmp" -File -Force -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $tmpFile.FullName -Force -ErrorAction SilentlyContinue
        }

        # Restart Explorer so StartTileData.dll initializes fresh and reads the 3-pin MDM policy
        if (-not (Test-ProcessActive -Name "explorer")) {
            Start-Process "explorer.exe"
            Start-Sleep -Milliseconds 800
        }

        # 5. Trigger StartMenuExperienceHost respawn via COM IApplicationActivationManager with deterministic RCW release
        $appActivator = $null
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
        } catch {
            Write-DeployLog -Message "Phase 7: COM AppActivator failed (StartMenuExperienceHost activation): $($_.Exception.Message)" -Level "WARN"
        } finally {
            if ($null -ne $appActivator -and [System.Runtime.InteropServices.Marshal]::IsComObject($appActivator)) {
                [void][System.Runtime.InteropServices.Marshal]::FinalReleaseComObject($appActivator)
            }
        }

        # Wait up to 4500 ms for StartMenuExperienceHost to write a valid compiled start2.bin (> 1024 B)
        $compiledBinPath = Join-Path -Path $startStatePath -ChildPath "start2.bin"
        $elapsed = 0
        while ($elapsed -lt 4500) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 250
            $elapsed += 250
            if (Test-Path -LiteralPath $compiledBinPath) {
                $fileInfo = Get-Item -LiteralPath $compiledBinPath -Force -ErrorAction SilentlyContinue
                if ($null -ne $fileInfo -and $fileInfo.Length -gt 1024) {
                    Start-Sleep -Milliseconds 600
                    break
                }
            }
        }

        # Record signature for WinUltix Audit compatibility ONLY if start2.bin passes size validation
        $newBinSize = 0
        if (Test-Path -LiteralPath $compiledBinPath) {
            $finalBinInfo = Get-Item -LiteralPath $compiledBinPath -Force -ErrorAction SilentlyContinue
            if ($null -ne $finalBinInfo) { $newBinSize = [int]$finalBinInfo.Length }
        }
        if ($newBinSize -gt 1024) {
            if (-not (Test-Path -LiteralPath "HKCU:\Software\WinUltix")) {
                New-Item -Path "HKCU:\Software\WinUltix" -Force | Out-Null
            }
            Set-ItemProperty -LiteralPath "HKCU:\Software\WinUltix" -Name "StartMenuClearedSize" -Value $newBinSize -Type DWord -Force
            Write-DeployLog -Message "Phase 7: Native start2.bin compiled ($newBinSize B); StartMenuClearedSize recorded."
        } else {
            Write-DeployLog -Message "Phase 7: Native start2.bin validation failed ($newBinSize B; expected > 1024 B). StartMenuClearedSize not written." -Level "WARN"
        }
    } catch {
        Write-DeployLog -Message "Phase 7: Start Menu native compilation note: $($_.Exception.Message)" -Level "WARN"
    } finally {
        # 6. Clean up all temporary MDM locks (incl. legacy paths) so the user can freely pin/unpin items afterwards
        foreach ($polPath in @($policyDevicePath, $policyLegacyPath, $policyUserPath, $policyUserLegacyPath)) {
            if (Test-Path -LiteralPath $polPath) {
                Remove-ItemProperty -LiteralPath $polPath -Name "ConfigureStartPins" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -LiteralPath $polPath -Name "ConfigureStartPins_ProviderSet" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -LiteralPath $polPath -Name "ConfigureStartPins_WinningProvider" -Force -ErrorAction SilentlyContinue
            }
        }
        $providerRootKey = "HKLM:\SOFTWARE\Microsoft\PolicyManager\Providers\$provGuid"
        if (Test-Path -LiteralPath $providerRootKey) {
            Remove-Item -LiteralPath $providerRootKey -Recurse -Force -ErrorAction SilentlyContinue
        }
        if (-not $hadEnrollmentBefore -and (Test-Path -LiteralPath $enrollmentPath)) {
            Remove-Item -LiteralPath $enrollmentPath -Recurse -Force -ErrorAction SilentlyContinue
        }
        [void](Stop-ProcessSafe -Names @("StartMenuExperienceHost"))
        if (-not (Test-ProcessActive -Name "explorer")) {
            Start-Process "explorer.exe"
        }
    }

    # 7. Provision Default User profile with LayoutModification.json only and purge stale Default start*.bin* (parity with WinUltix Z3)
    $defaultShellPath = "$env:SystemDrive\Users\Default\AppData\Local\Microsoft\Windows\Shell"
    if (-not (Test-Path -LiteralPath $defaultShellPath)) {
        New-Item -Path $defaultShellPath -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    }
    $defaultJsonPath = Join-Path -Path $defaultShellPath -ChildPath "LayoutModification.json"
    try {
        [System.IO.File]::WriteAllText($defaultJsonPath, $cleanPinsJson, $script:Utf8NoBom)
    } catch {
        Write-DeployLog -Message "Phase 7: Failed to write Default LayoutModification.json: $($_.Exception.Message)" -Level "WARN"
    }

    $defaultPkgPath = "$env:SystemDrive\Users\Default\AppData\Local\Packages"
    if (Test-Path -LiteralPath $defaultPkgPath) {
        foreach ($defPkg in @(Get-ChildItem -LiteralPath $defaultPkgPath -Filter "Microsoft.Windows.StartMenuExperienceHost_*" -Directory -ErrorAction SilentlyContinue)) {
            $defState = Join-Path -Path $defPkg.FullName -ChildPath "LocalState"
            if (Test-Path -LiteralPath $defState) {
                foreach ($defBin in @(Get-ChildItem -LiteralPath $defState -Filter "start*.bin*" -File -Force -ErrorAction SilentlyContinue)) {
                    Remove-Item -LiteralPath $defBin.FullName -Force -ErrorAction SilentlyContinue
                }
            }
        }
    }
}

# ==========================================
# PHASE 8: SAFE FEATURES ON DEMAND (FOD) REMOVAL
# I query installed capabilities once before iterating and strip only the 9
# universally safe OptIn=$false FODs (parity with WinUltix Z2_Bloatware).
# Inbox NIC drivers (Wifi.Client / Ethernet.Client), VBSCRIPT, WMIC, Windows Hello
# Face, Speech API, Handwriting, IE Mode, and Print Management are preserved in LTI.
# Orphaned Appx Framework GC (formerly Phase 9) is intentionally deferred to WinUltix
# after first boot and DCH driver installation to avoid OOBE AppxDeploymentServer races.
# ==========================================
Update-Progress -Percent 70 -Message "Phase 8: Scanning installed Features on Demand (FOD)..."

$safeFodPatterns = @(
    "Print.Fax.Scan~*",
    "App.StepsRecorder~*",
    "Media.WindowsMediaPlayer~*",
    "MathRecognizer~*",
    "App.Support.QuickAssist~*",
    "Microsoft.Windows.WordPad~*",
    "OneCoreUAP.OneSync~*",
    "Microsoft.Wallpapers.Extended~*",
    "XPS.Viewer~*"
)

$installedCaps = @(Get-WindowsCapability -Online -ErrorAction SilentlyContinue | Where-Object { $_.State -eq 'Installed' })
$capsToRemove  = [System.Collections.Generic.List[object]]::new()
$seenCaps      = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($cap in $installedCaps) {
    if ([string]::IsNullOrWhiteSpace($cap.Name) -or $seenCaps.Contains($cap.Name)) { continue }
    foreach ($pat in $safeFodPatterns) {
        if ($cap.Name -like $pat) {
            $capsToRemove.Add($cap)
            [void]$seenCaps.Add($cap.Name)
            break
        }
    }
}

$totalFod   = $capsToRemove.Count
$currentFod = 0
$fodRemoved = 0
$fodFailed  = 0

if ($totalFod -gt 0) {
    foreach ($cap in $capsToRemove) {
        $currentFod++
        # Scaling smoothly from 70% to 92% of the progress bar
        $percent = 70 + [int](($currentFod / $totalFod) * 22)

        $shortCapName = ($cap.Name -split '~')[0]
        Update-Progress -Percent $percent -Message "Removing FOD ($currentFod/$totalFod): $shortCapName"

        try {
            Remove-WindowsCapability -Online -Name $cap.Name -ErrorAction Stop | Out-Null
            $fodRemoved++
        } catch {
            $fodFailed++
            Write-DeployLog -Message "Phase 8: FOD removal skipped for $($cap.Name): $($_.Exception.Message)" -Level "WARN"
        }
    }
} else {
    Update-Progress -Percent 92 -Message "Phase 8: No target FOD components installed."
}
Write-DeployLog -Message "Phase 8: FOD removal done | Removed=$fodRemoved/$totalFod, Failed=$fodFailed"

# ==========================================
# PHASE X: WINULTIX PRIVACY & KERNEL SERVICES ENFORCEMENT
# ==========================================
Update-Progress -Percent 95 -Message "Phase X: Kernel services enforcement..."

$cdm = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
Remove-Item -Path "$cdm\Subscriptions" -Recurse -ErrorAction SilentlyContinue
Remove-Item -Path "$cdm\SuggestedApps" -Recurse -ErrorAction SilentlyContinue

function Set-RegKey {
    param(
        [string]$Path,
        [string]$Name,
        $Value,
        [Microsoft.Win32.RegistryValueKind]$Type = [Microsoft.Win32.RegistryValueKind]::Unknown
    )
    try {
        if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force -ErrorAction Stop | Out-Null }
        if ($Type -eq [Microsoft.Win32.RegistryValueKind]::Unknown) {
            Set-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -Force -ErrorAction Stop
        } else {
            Set-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -Type $Type -Force -ErrorAction Stop
        }
    } catch {
        Write-DeployLog -Message "Phase X: Set-RegKey failed for ${Path}\${Name}: $($_.Exception.Message)" -Level "WARN"
    }
}

# --- 1. Restore Windows Security Tray Icon after Explorer restart ---
Write-DeployLog -Message "Phase X: Restoring Windows Security Tray Icon..."
Set-RegKey -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" -Name "SecurityHealth" -Value "`"$env:SystemRoot\system32\SecurityHealthSystray.exe`"" -Type String

# --- 2. Universal Services Enforcement (Zero Ghost Keys + Per-User 0x40 Support) ---
Write-DeployLog -Message "Phase X: Enforcing Kernel Services configuration..."

function Set-ServiceStartSafe {
    param(
        [Parameter(Mandatory=$true)][string]$ServiceName,
        [Parameter(Mandatory=$true)][ValidateSet(2, 3, 4)][int]$StartValue
    )

    $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName"
    if (-not (Test-Path -LiteralPath $svcRegPath)) { return "Absent" }

    try {
        # I mutate only existing SCM keys with explicit DWord typing so absent services never leave ghost keys
        Set-ItemProperty -LiteralPath $svcRegPath -Name "Start" -Value $StartValue -Type DWord -Force -ErrorAction Stop

        if ($StartValue -in @(3, 4)) {
            Remove-ItemProperty -LiteralPath $svcRegPath -Name "DelayedAutostart" -Force -ErrorAction SilentlyContinue
        }

        # Handle Per-User service templates (SERVICE_USER_SERVICE = 0x40)
        $svcProps = Get-ItemProperty -LiteralPath $svcRegPath -Name "Type" -ErrorAction SilentlyContinue
        $svcType  = if ($null -ne $svcProps) { $svcProps.Type } else { $null }
        if ($null -ne $svcType -and (([int]$svcType -band 0x40) -ne 0)) {
            if ($StartValue -eq 4) {
                # Clear UserServiceFlags=0 so SCM stops spawning per-session _LUID instances (parity with WinUltix Z4 audit)
                Set-ItemProperty -LiteralPath $svcRegPath -Name "UserServiceFlags" -Value 0 -Type DWord -Force -ErrorAction Stop
            } elseif ($StartValue -in @(2, 3)) {
                Set-ItemProperty -LiteralPath $svcRegPath -Name "UserServiceFlags" -Value 3 -Type DWord -Force -ErrorAction Stop
            }

            $subSvcs = @(Get-Service -Name "${ServiceName}_*" -ErrorAction SilentlyContinue)
            try {
                foreach ($sub in $subSvcs) {
                    $subRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($sub.Name)"
                    if (Test-Path -LiteralPath $subRegPath) {
                        Set-ItemProperty -LiteralPath $subRegPath -Name "Start" -Value $StartValue -Type DWord -Force -ErrorAction SilentlyContinue
                        if ($StartValue -in @(3, 4)) {
                            Remove-ItemProperty -LiteralPath $subRegPath -Name "DelayedAutostart" -Force -ErrorAction SilentlyContinue
                        }
                    }
                }
            } finally {
                foreach ($sub in $subSvcs) { if ($null -ne $sub) { $sub.Dispose() } }
            }
        }
        return "Updated"
    } catch {
        Write-DeployLog -Message "Phase X: Service '$ServiceName' update failed: $($_.Exception.Message)" -Level "WARN"
        return "Failed"
    }
}

$svcDisabled = 0
$svcManual   = 0
$svcAbsent   = 0
$svcFailed   = 0

$servicesToDisable = @(
    # Core Telemetry & Error Reporting
    "DiagTrack", "dmwappushservice", "InventorySvc", "PcaSvc", "WerSvc",
    "wercplsupport", "wisvc",
    # Consumer, AI & Legacy Bloat
    "MapsBroker", "RetailDemo", "WalletService", "SEMgrSvc",
    "WSAIFabricSvc", "Fax", "RemoteRegistry", "PhoneSvc",
    # Per-User Sync Templates (Type 0x40 - matched to stripped Mail/Calendar/People/OneSync)
    "OneSyncSvc", "PimIndexMaintenanceSvc", "UnistoreSvc", "UserDataSvc"
)
foreach ($service in $servicesToDisable) {
    $res = Set-ServiceStartSafe -ServiceName $service -StartValue 4
    if ($res -eq "Updated") { $svcDisabled++ }
    elseif ($res -eq "Absent") { $svcAbsent++ }
    else { $svcFailed++ }
}

$servicesToManual = @(
    "XblAuthManager", "XblGameSave", "XboxNetApiSvc", "XboxGipSvc",
    "FrameServer", "FrameServerMonitor"
)
foreach ($service in $servicesToManual) {
    $res = Set-ServiceStartSafe -ServiceName $service -StartValue 3
    if ($res -eq "Updated") { $svcManual++ }
    elseif ($res -eq "Absent") { $svcAbsent++ }
    else { $svcFailed++ }
}
Write-DeployLog -Message "Phase X: Services done | Disabled=$svcDisabled, Manual=$svcManual, Absent=$svcAbsent, Failed=$svcFailed"

# --- 3. Enforcing Fullscreen Optimizations & Flip Model (Bypass DWM/DXGI reset) ---
Write-DeployLog -Message "Phase X: Enforcing GameDVR, Fullscreen Optimizations & Flip Model..."
Set-RegKey -Path "HKCU:\System\GameConfigStore" -Name "GameDVR_Enabled" -Value 0 -Type DWord
Set-RegKey -Path "HKCU:\System\GameConfigStore" -Name "GameDVR_CapFrameRate" -Value 0 -Type DWord
Set-RegKey -Path "HKCU:\System\GameConfigStore" -Name "GameDVR_FSEBehavior" -Value 2 -Type DWord
Set-RegKey -Path "HKCU:\System\GameConfigStore" -Name "GameDVR_FSEBehaviorMode" -Value 2 -Type DWord
Set-RegKey -Path "HKCU:\System\GameConfigStore" -Name "GameDVR_HonorUserFSEBehaviorMode" -Value 1 -Type DWord

$dxKey = "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences"
$dxCur = (Get-ItemProperty -LiteralPath $dxKey -Name "DirectXUserGlobalSettings" -ErrorAction SilentlyContinue).DirectXUserGlobalSettings
if ([string]::IsNullOrWhiteSpace($dxCur)) {
    $dxNew = "SwapEffectUpgradeEnable=1;"
} elseif ($dxCur -match 'SwapEffectUpgradeEnable=\d') {
    $dxNew = $dxCur -replace 'SwapEffectUpgradeEnable=\d', 'SwapEffectUpgradeEnable=1'
} else {
    $dxNew = ($dxCur.TrimEnd(';')) + ";SwapEffectUpgradeEnable=1;"
}
Set-RegKey -Path $dxKey -Name "DirectXUserGlobalSettings" -Value $dxNew -Type String

& gpupdate.exe /force 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-DeployLog -Message "Phase X: gpupdate /force exited with code $LASTEXITCODE" -Level "WARN"
} else {
    Write-DeployLog -Message "Phase X: gpupdate /force completed successfully."
}

Update-Progress -Percent 100 -Message "Optimization complete! Preparing to restart..."

} catch {
    $script:FatalError = $true
    Write-DeployLog -Message "Unhandled deployment error at line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)" -Level "ERROR"
} finally {
    Write-DeployLog -Message "Closing Splash UI and releasing GDI resources..."
    if ($null -ne $splashForm) {
        try {
            if (-not $splashForm.IsDisposed) {
                $splashForm.Close()
                $splashForm.Dispose()
            }
        } catch {
            # Ignore disposal race if handle was already torn down
        }
    }
    if ($null -ne $titleFont)  { $titleFont.Dispose() }
    if ($null -ne $actionFont) { $actionFont.Dispose() }

    # Self-clean %SystemRoot%\Temp\AutoUltixed ONLY when executed from the local staging directory
    $stagingDir = Join-Path -Path $env:SystemRoot -ChildPath "Temp\AutoUltixed"
    if (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) {
        try {
            $fullScriptDir  = [System.IO.Path]::GetFullPath((Split-Path -Path $PSCommandPath -Parent)).TrimEnd('\')
            $fullStagingDir = [System.IO.Path]::GetFullPath($stagingDir).TrimEnd('\')
            if ($fullScriptDir.Equals($fullStagingDir, [System.StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $fullStagingDir)) {
                Remove-Item -LiteralPath $fullStagingDir -Recurse -Force -ErrorAction Stop
                Write-DeployLog -Message "Staging directory cleaned up: $fullStagingDir"
            }
        } catch {
            Write-DeployLog -Message "Staging cleanup skipped: $($_.Exception.Message)" -Level "WARN"
        }
    }
    Write-DeployLog -Message "=== AutoUltixed Deployment Finished | FatalError=$script:FatalError ==="
}

# ==========================================
# PHASE 11: NATIVE WINFORMS COMPLETION DIALOG & REBOOT
# ==========================================
$msgText = if ($script:FatalError) {
    "AutoUltixed finished with errors. Inspect %SystemRoot%\Temp\AutoUltixed.log after restart.`r`nClick OK to restart the workstation."
} else {
    "AutoUltixed configuration completed successfully! Click OK to restart the workstation and apply settings."
}
$msgIcon = if ($script:FatalError) {
    [System.Windows.Forms.MessageBoxIcon]::Warning
} else {
    [System.Windows.Forms.MessageBoxIcon]::Information
}

[void][System.Windows.Forms.MessageBox]::Show(
    $msgText,
    "AutoUltixed",
    [System.Windows.Forms.MessageBoxButtons]::OK,
    $msgIcon,
    [System.Windows.Forms.MessageBoxDefaultButton]::Button1,
    [System.Windows.Forms.MessageBoxOptions]::DefaultDesktopOnly
)

Restart-Computer -Force
