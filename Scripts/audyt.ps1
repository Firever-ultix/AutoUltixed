Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   KOMPLEKSOWY AUDYT KONFIGURACJI GAMINGOWEJ (ZTD Check)  " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host ""

function Test-RegValue {
    param (
        [string]$Path,
        [string]$Name,
        [string]$ExpectedValue,
        [string]$Description
    )
    
    try {
        $actualValue = (Get-ItemProperty -Path $Path -Name $Name -ErrorAction Stop).$Name
        if ([string]$actualValue -eq $ExpectedValue) {
            Write-Host "[ OK ] $Description" -ForegroundColor Green
        } else {
            Write-Host "[BŁĄD] $Description (Oczekiwano: $ExpectedValue, Jest: $actualValue)" -ForegroundColor Red
        }
    } catch {
        Write-Host "[BRAK] $Description (Klucz lub wartość nie istnieje!)" -ForegroundColor Red
    }
}

function Test-AppxRemoved {
    param ([string]$AppName)
    
    # Szybkie zapytanie o konkretną paczkę (bez obciążania systemu skanowaniem całości)
    $app = Get-AppxPackage -Name $AppName -AllUsers -ErrorAction SilentlyContinue
    if ($null -eq $app) {
        Write-Host "[ OK ] Paczka Appx wycięta: $AppName" -ForegroundColor Green
    } else {
        Write-Host "[BŁĄD] Znaleziono zablokowaną paczkę Appx: $AppName" -ForegroundColor Red
    }
}

function Test-CapabilityRemoved {
    param ([string]$CapName)
    
    $cap = Get-WindowsCapability -Online -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*$CapName*" -and $_.State -eq 'Installed' }
    if ($null -eq $cap) {
        Write-Host "[ OK ] Funkcja wbudowana (FOD) usunięta: $CapName" -ForegroundColor Green
    } else {
        Write-Host "[BŁĄD] Funkcja wbudowana nadal zainstalowana: $($cap.Name)" -ForegroundColor Red
    }
}

# 1. Pasek zadań, Start i UX
Test-RegValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search" -Name "SearchboxTaskbarMode" -ExpectedValue "0" -Description "Ukrycie paska wyszukiwania"
Test-RegValue -Path "HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start" -Name "ConfigureStartPins" -ExpectedValue '{"pinnedList": [{"desktopAppLink": "%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Microsoft Edge.lnk"}, {"desktopAppLink": "%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Eksplorator.lnk"}, {"packagedAppId": "windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel"}]}' -Description "Polisa czystego Menu Start (MDM)"
Test-RegValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings" -Name "TaskbarEndTask" -ExpectedValue "1" -Description "Zakończ zadanie na pasku zadań (Wersja 25H2+)"

# 2. Optymalizacja Jądra i Procesora (Gaming)
Test-RegValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" -Name "Win32PrioritySeparation" -ExpectedValue "40" -Description "Harmonogram CPU dla gier (0x28 Hex = 40 Dec)"
Test-RegValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" -Name "PowerThrottlingOff" -ExpectedValue "1" -Description "Wyłączenie dławienia zasilania (Power Throttling)"
Test-RegValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "DisablePagingExecutive" -ExpectedValue "1" -Description "Zakaz stronicowania jądra (DisablePagingExecutive)"
Test-RegValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" -Name "Enabled" -ExpectedValue "0" -Description "Wyłączenie izolacji rdzenia (HVCI / VBS)"

# 3. Karta Graficzna, Sieć multimediów i Urządzenia Wejścia
Test-RegValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -Name "HwSchMode" -ExpectedValue "2" -Description "Włączenie HAGS (DLSS 3/4 Frame Generation)"
Test-RegValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" -Name "NetworkThrottlingIndex" -ExpectedValue "4294967295" -Description "Wyłączenie dławienia sieci multimediów (FFFFFFFF Hex)"
Test-RegValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" -Name "SystemResponsiveness" -ExpectedValue "0" -Description "Maksymalna responsywność systemu (0%)"
Test-RegValue -Path "HKCU:\Control Panel\Mouse" -Name "MouseSpeed" -ExpectedValue "0" -Description "Twarde wyłączenie akceleracji wskaźnika (Raw Input)"

# 4. Telemetria, Usługi i Prywatność
Test-RegValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -ExpectedValue "0" -Description "Całkowita blokada Telemetrii"
Test-RegValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" -Name "AllowGameDVR" -ExpectedValue "0" -Description "Wyłączenie nakładki Xbox GameDVR"
Test-RegValue -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WSearch" -Name "Start" -ExpectedValue "4" -Description "Całkowite wyłączenie Indeksowania (WSearch)"

# 5. Fizyczna obecność OneDrive na dysku
$odPath = "$env:LOCALAPPDATA\Microsoft\OneDrive"
if (-not (Test-Path $odPath)) {
    Write-Host "[ OK ] OneDrive zostal calkowicie usuniety z systemu." -ForegroundColor Green
} else {
    Write-Host "[BŁĄD] Znaleziono fizyczny folder OneDrive w profilu!" -ForegroundColor Red
}

# 6. Sprawdzenie Algorytmu Nagle'a na aktywnych kartach sieciowych
$adapters = Get-WmiObject Win32_NetworkAdapterConfiguration | Where-Object {$_.IPEnabled -eq $true}
$nagleDisabled = $true
foreach ($adapter in $adapters) {
    $path = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.SettingID)"
    try {
        $tcpAck = (Get-ItemProperty -Path $path -Name "TcpAckFrequency" -ErrorAction Stop).TcpAckFrequency
        $tcpNoDelay = (Get-ItemProperty -Path $path -Name "TCPNoDelay" -ErrorAction Stop).TCPNoDelay
        if ($tcpAck -ne 1 -or $tcpNoDelay -ne 1) { 
            $nagleDisabled = $false 
        }
    } catch {
        $nagleDisabled = $false
    }
}

if ($nagleDisabled) {
    Write-Host "[ OK ] Algorytm Nagle'a wyłączony na aktywnych kartach (Ping Optimizer)." -ForegroundColor Green
} else {
    Write-Host "[BŁĄD] Algorytm Nagle'a NIE JEST w pełni wyłączony w TCP/IP!" -ForegroundColor Red
}

# 7. Pełna Weryfikacja Wszystkich Zablokowanych Usług
Write-Host "`n--- Weryfikacja Wszystkich Zablokowanych Usług ---" -ForegroundColor Cyan
$allServicesToAudit = @(
    "wuqisvc", "InventorySvc", "whesvc", "CDPSvc", "DPS", "WdiSystemHost", "lfsvc", 
    "SysMain", "WSLService", "WSAIFabricSvc", "PcaSvc", "Spooler", "PrintNotify", "Fax",
    "XblAuthManager", "XblGameSave", "XboxNetApiSvc", "XboxGipSvc", "TermService", 
    "RemoteRegistry", "WbioSrvc", "SensorDataService", "SensorService", "SensrSvc", 
    "TrkWks", "PhoneSvc", "icssvc", "WwanSvc", "edgeupdate", "edgeupdatem", 
    "FrameServer", "FrameServerMonitor", "WSearch", "MapsBroker", "RetailDemo"
)

$uslugiBledy = 0
foreach ($svc in $allServicesToAudit) {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$svc"
    try {
        $stan = (Get-ItemProperty -Path $regPath -Name "Start" -ErrorAction Stop).Start
        if ($stan -ne 4) {
            Write-Host "[BŁĄD] Usługa $svc jest włączona (Status: $stan)!" -ForegroundColor Red
            $uslugiBledy++
        }
    } catch {
        # Jeśli klucz w ogóle nie istnieje, to znaczy że usługi fizycznie nie ma (co też jest OK)
    }
}
if ($uslugiBledy -eq 0) { Write-Host "[ OK ] Wszystkie $($allServicesToAudit.Count) krytyczne usługi są wyłączone." -ForegroundColor Green }


# 8. Pełna Weryfikacja Paczek Appx
Write-Host "`n--- Weryfikacja Wszystkich Usuniętych Paczek Appx ---" -ForegroundColor Cyan
$allAppxToAudit = @(
"*3DBuilder*", "*3DViewer*", "*Bing*", "*BingNews*", "*BingWeather*", "*Clipchamp*",
"*DevHome*", "*PowerAutomateDesktop*", "*Copilot*", "*Store.Engagement*", "*Edge.GameAssist*",
"*Family*", "*FeedbackHub*", "*GetHelp*", "*windowscommunicationsapps*",
"*WindowsMaps*", "*MixedReality*", "*ZuneVideo*", "*ZuneMusic*", "*Gaming*",
"*MicrosoftOfficeHub*", "*OneDriveSync*", "*OneNote*", "*OutlookForWindows*",
"*People*", "*Photos*", "*QuickAssist*", "*SkypeApp*", "*SolitaireCollection*",
"*MSTeams*", "*MicrosoftTeams*", "*Getstarted*", "*Todos*", "*XboxApp*", "*XboxGamingOverlay*",
"*XboxSpeechToTextOverlay*", "*XboxIdentityProvider*", "*YourPhone*", "*Cortana*",
"*WindowsAlarms*", "*SoundRecorder*","*Client.WebExperience*", "*Xbox*", "*CrossDevice*"
)

$appxBledy = 0
foreach ($appx in $allAppxToAudit) {
    if (Get-AppxPackage -Name $appx -AllUsers -ErrorAction SilentlyContinue) {
        Write-Host "[BŁĄD] Znaleziono paczkę Appx: $appx" -ForegroundColor Red
        $appxBledy++
    }
}
if ($appxBledy -eq 0) { Write-Host "[ OK ] Czysto. Żadna z zakazanych paczek Appx nie została znaleziona." -ForegroundColor Green }

# 9. Weryfikacja usuniętych komponentów systemowych (Capabilities)
Write-Host "`n--- Weryfikacja Funkcji Opcjonalnych (FOD) ---" -ForegroundColor Cyan
Test-CapabilityRemoved -CapName "Wifi.Client"
Test-CapabilityRemoved -CapName "Browser.InternetExplorer"
Test-CapabilityRemoved -CapName "App.StepsRecorder"
Test-CapabilityRemoved -CapName "Hello.Face"
Test-CapabilityRemoved -CapName "Print.Fax.Scan"
Test-CapabilityRemoved -CapName "Media.WindowsMediaPlayer"
Test-CapabilityRemoved -CapName "MathRecognizer"
Test-CapabilityRemoved -CapName "App.Support.QuickAssist"
Test-CapabilityRemoved -CapName "Microsoft.Windows.WordPad"
Test-CapabilityRemoved -CapName "OneCoreUAP.OneSync"
Test-CapabilityRemoved -CapName "Microsoft.Wallpapers.Extended"
Test-CapabilityRemoved -CapName "VBSCRIPT"
Test-CapabilityRemoved -CapName "Print.Management.Console"
Test-CapabilityRemoved -CapName "Language.Handwriting"
Test-CapabilityRemoved -CapName "Language.Speech"


Write-Host ""
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "Audyt zakonczony. Wcisnij ENTER, aby zamknac..."
Read-Host