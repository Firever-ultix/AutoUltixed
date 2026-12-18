<div align="center"> <h1>⚡ AutoUltixed 2.0</h1> <p><b>Clean, Lightweight Windows 11 & 10 Automated Installer Baseline</b></p> <p><i>Skip the bloat, Microsoft Account wall, and AI clutter before you even reach the desktop—using 3 readable text files on top of an untouched Microsoft ISO.</i></p> </div>

> 🔗 **Part of the Ultix Ecosystem:** Clean, pre-debloated Windows 11/10 ISO deployment → **[AutoUltixed](https://github.com/Firever-ultix/AutoUltixed)** Live post-install hardware, gaming & OS tuning → **[WinUltix](https://github.com/Firever-ultix/WinUltix)**

---

Most "clean Windows" solutions force an ugly choice: shady third-party custom ISOs that break Windows Update and fail `sfc /scannow`, or aggressive scripts that silently wipe the wrong disk or break Bluetooth, printing, and Game Pass.

I built **AutoUltixed** to be the clean, transparent alternative. You start with an **official, untouched Microsoft ISO** and add 3 plain-text files to your USB drive. Windows installs normally—you still pick your language, edition, target drive, and local username—while AutoUltixed strips the junk, locks down OneDrive and AI clutter, and delivers a fast, clean desktop ready for drivers and games.

---

### ✨ What You Get Out of the Box (Day 0)

* **Local Account, Zero Nag Screens:** Automatically bypasses the online Microsoft Account wall (`BypassNRO`) and skips telemetry, OEM registration, and Wi-Fi setup prompts during OOBE.
* **No OneDrive, No Recall, No Copilot:** OneDrive is stopped cleanly before your profile is even created—saving 430+ MB and background sync overhead **without breaking `sfc /scannow`**. Windows Recall, Copilot AI, Widgets, Bing Search, Clipchamp, and pre-installed promo apps are removed automatically.
* **A Clean Desktop From Minute One:** You land on a tidy **3-icon Start Menu** (*Edge, Settings, File Explorer*—freely editable afterward), the **classic alphabetical All Apps list** (Windows 11 25H2/26H2), the **classic right-click menu**, and zero "Recommended" or ad clutter.
* **Smart Desktop & Laptop Power Baseline:** Auto-detects whether your PC has a battery or UPS. Desktops reclaim gigabytes by disabling Hibernation; laptops keep Hibernation intact for critical-battery safety and get sensible AC vs. battery timeouts. Stops OLED/IPS auto-dimming (CABC) and AC USB sleep dropouts for DACs, VR headsets, and wireless mice.
* **Snappy Gaming & Input Defaults:** Configures 1:1 raw mouse input (no acceleration), responsive foreground CPU scheduling (`Win32PrioritySeparation = 0x26`), Flip Model & Fullscreen Optimizations with GameDVR off, Windows 11 global timer resolution propagation, and low-latency network defaults (Nagle & global RSC off, RSS on).
* **Full Visibility While It Runs:** No silent black windows. A live progress screen shows every step in real time, and a complete log is saved to `C:\Windows\Temp\AutoUltixed.log` so you can verify everything after the reboot.

---

### 🛡️ Safe for Everyday PCs, Laptops & Anti-Cheats

AutoUltixed 2.0 is intentionally designed as a **universal, non-destructive baseline**:

* **Your Daily Features Just Work:** Microsoft Store, WinGet, Steam, Xbox / Game Pass, Game Bar (essential for dual-CCD AMD Ryzen X3D core parking), Photos, Camera, Printing & Print to PDF, Bluetooth, Windows Hello, Wi-Fi/Ethernet inbox drivers, and chipset installers (`VBSCRIPT`/`WMIC`) all work out of the box.
* **100% Anti-Cheat & Windows Update Safe:** Does not disable Core Isolation/HVCI, does not patch system binaries, and leaves `WinSxS` intact (`sfc /scannow` passes cleanly from day zero). Fully compatible with Riot Vanguard, EasyAntiCheat, BattlEye, and Ricochet.
* **You Control the Disk:** Setup pauses at the partition screen so you never accidentally format a secondary SSD or HDD.

---

### 🧭 AutoUltixed vs. WinUltix: What Happens Now vs. Later

AutoUltixed gives you a **clean, safe starting point** on any PC. Once you install your GPU, chipset, and network drivers, you can optionally run **[WinUltix](https://github.com/Firever-ultix/WinUltix)** to go deeper—or cleanly revert settings with a single click.

| Area | **AutoUltixed** *(Day-0 Installer Baseline)* | **WinUltix** *(Post-Install Tuner & 1-Click Revert)* |
| :--- | :--- | :--- |
| **Apps, AI & OneDrive** | Strips obvious bloatware, Recall, Copilot, OneDrive (SFC-clean), and 9 universally safe optional components. | Inspect & remove optional apps (*Xbox, Photos, Camera, OEM tools*), orphaned UWP frameworks, 20 FODs, and CBS stubs—or restore anytime. |
| **Start Menu & UI** | Clean 3-icon Start Menu, classic All Apps list, classic right-click menu, no ads/Widgets. | Full backup/revert for Start Menu & Explorer tweaks, taskbar alignment, clock seconds, and live `UCPD.sys` detection. |
| **Services & Tasks** | Disables 19 safe telemetry/bloat services and telemetry tasks (keeps Print, Search, Bluetooth, Xbox, Hello). | Switch between reversible **Office (12)** and **Gaming (60)** service profiles, plus dark searchable managers for Services, Tasks & Startup. |
| **Privacy & Security** | Blocks telemetry and 10 non-intrusive mobile app permissions. | Apply 53 granular privacy rules, **16 Encrypted/Parental DNS (DoH)** profiles, 4-layer USB/BadUSB guards, and `.exe` execution locks. |
| **Hardware & Latency** | Global RSS/RSC, lightweight Nagle, kernel timer flag, and safe desktop/laptop power defaults. | Per-NIC NDIS/WDF tuning, **GPU/NIC IRQ offload**, **CPU Affinity Lasso** (AMD X3D / Intel Hybrid), **USB Port Topology Map**, **Live DPC Latency Monitor**, **WHEA OC Decoder**, NVMe APST / PCIe ASPM, and 0.5ms TSC Timer. |
| **Maintenance & Repair** | Leaves `WinSxS` / `sfc /scannow` 100% clean from day zero. | Clean old drivers/shader caches, reclaim 5–15 GB via `DISM /ResetBase`, and run 1-click fixes for Store, Xbox, Network, Printing & Windows Update. |

---

### 🚀 Installation Guide (3 Steps)

#### Step 1: Create a Bootable Windows USB

1. Download an official, untouched **Windows 11 (24H2 / 25H2 / 26H2)** or **Windows 10 (22H2)** ISO from Microsoft.
2. Flash it to a USB drive using [Rufus](https://rufus.ie/) or the Media Creation Tool.
   * *In Rufus, leave all Rufus unattended checkboxes **unchecked**—AutoUltixed handles everything natively.*

#### Step 2: Copy AutoUltixed Files to the USB Drive

Copy the files from this repository onto your bootable USB drive:

```text
USB_DRIVE:\
├── sources\
│   └── ei.cfg                     <-- Optional: unlocks Home/Pro edition picker on OEM laptops
├── Scripts\
│   ├── User_Setup.ps1             <-- Post-OOBE debloat, Start Menu compiler & live progress UI
│   └── tweaki.reg                 <-- Clean UI, input, privacy & scheduler registry baseline
├── autounattend.xml               <-- MUST be in the root folder of the USB drive
└── ... (standard Windows installation files)
```

#### Step 3: Boot, Install & Let It Finish

1. Boot from the USB drive and pick your language, Windows edition, and target SSD/partition.
2. When OOBE asks for a user name, enter your desired **local account** name.
3. **Hands off once the desktop appears!** The **AutoUltixed Deployment** progress bar will run automatically, clean up its temporary staging files, and prompt you to click **OK** for a final restart.
4. After the reboot, install your latest chipset, GPU, audio, and network drivers—then optionally run **[WinUltix](https://github.com/Firever-ultix/WinUltix)** for hardware-specific tuning.

> 💡 **Installing on a laptop or pre-built PC with an OEM Home key in BIOS?** Copy `ei.cfg` from the `/Optional/` folder into `USB_DRIVE:\sources\ei.cfg` to unlock the full Windows Edition selection screen (Home / Pro / Education).

---

<details> <summary><b>🔬 Under the Hood: Technical Pipeline & Windows Internals (For Engineers)</b></summary>

#### Multi-Pass Deployment Architecture

| Pass | Key Technical Actions |
| :--- | :--- |
| **1. `windowsPE`** | Accepts EULA automatically; keeps language, edition, and disk partitioning manual (zero accidental wipes). |
| **2. `specialize`** | • Sets `BypassNRO = 1` and OneDrive GPO locks (`DisableFileSyncNGSC = 1`, `PreventNetworkTrafficPreUserSignIn = 1`).<br>• Mounts `C:\Users\Default\NTUSER.DAT` (`HKU\UltixDefault`) and strips `OneDriveSetup` from both 64-bit and `WOW6432Node` `Run` keys with language-independent, zero-exit handling—leaving `SystemRoot\OneDriveSetup.exe` stubs dormant for 100% clean `sfc /scannow`.<br>• Stages `Scripts\*` locally to `%SystemRoot%\Temp\AutoUltixed` using atomic commands strictly below Windows Setup's 259-character WCM SMI `<Path>` limit (`0x80220005`), making OOBE immune to USB removal or drive-letter shifts. |
| **3. `oobeSystem`** | • Suppresses EULA, OEM registration, wireless, and online account screens (`ProtectYourPC = 3`).<br>• Applies staged `tweaki.reg` directly via `reg.exe import`.<br>• Launches a single `powershell.exe -NoProfile -WindowStyle Minimized -ExecutionPolicy Bypass -File` process (no `-WindowStyle Hidden`, no nested PowerShell, no inline `-Command`). |
| **4. Desktop (`User_Setup.ps1`)** | • **Phase 0:** Opens UTF-8 No-BOM log (`%SystemRoot%\Temp\AutoUltixed.log`), waits for `FirstLogonAnim.exe` teardown with handle-safe polling, and opens a `TopMost` WinForms progress UI wrapped in global `try/catch/finally` with deterministic `.Dispose()`.<br>• **Phase 1:** SFC-clean OneDrive safety net (cleans residual tasks, Run keys, Desktop `NameSpace` CLSIDs, zombie keys; only runs `/uninstall` if an active `OneDrive.exe` exists).<br>• **Phase 2:** Single-pass CIM scheduled-task pacification across 9 telemetry branches + `\Microsoft\Windows\PI\Sqm-Tasks`—strictly protecting `PcaPatchDbTask`, `SdbinstMergeDbTask`, UEFI Secure Boot CA updates, and `XblGameSave`.<br>• **Phase 3:** Dual-hive (`HKLM`+`HKCU`) Recall & Copilot GPO lockdown, conditional Recall CBS removal, and single-snapshot Appx debloat (Provisioned removed *before* AllUsers + `AppxAllUserStore\Deprovisioned` locks) backed by WinUltix v3.45's anchored 24H2–26H2 whitelist.<br>• **Phase 4–6:** `POWERSHELL_TELEMETRY_OPTOUT=1`, Defender `SubmitSamplesConsent=2`, global TCP RSS Enabled / RSC Disabled (`Set-NetOffloadGlobalSetting`), lightweight per-NIC Nagle (`TcpAckFrequency=1`, `TCPNoDelay=1`), `GlobalTimerResolutionRequests=1`, and zero-WMI chassis-aware power (`SystemInformation.PowerStatus`) + CABC disable.<br>• **Phase 7:** Native on-the-fly `start2.bin` compiler via temporary spoofed MDM Enrollment + COM `IApplicationActivationManager` (`FinalReleaseComObject` in `finally`), locked handle evacuation via `%TEMP%`, `> 1024 B` validation for `HKCU:\Software\WinUltix\StartMenuClearedSize`, full MDM lock teardown, and UTF-8 No-BOM `LayoutModification.json` provisioning for `C:\Users\Default`.<br>• **Phase 8:** Single-snapshot removal of 9 universally safe `OptIn=$false` FODs.<br>• **Phase X & 11:** Zero-ghost-key `Set-ServiceStartSafe` with Per-User `0x40` (`UserServiceFlags=0` + `_LUID` sub-instance) support, `GameConfigStore` + non-destructive `SwapEffectUpgradeEnable=1;` merge, `gpupdate /force`, guarded self-deletion of `%SystemRoot%\Temp\AutoUltixed`, native WinForms `MessageBox` (`DefaultDesktopOnly`), and clean reboot. |

#### Code & Antivirus Hygiene

* **100% Plain Text, 7-Bit ASCII & UTF-8 No-BOM:** Every file (`autounattend.xml`, `User_Setup.ps1`, `tweaki.reg`, `ei.cfg`) is directly auditable with zero obfuscation, zero compiled binaries, zero `-WindowStyle Hidden` flags, and zero `Wscript.Shell` COM popups.
* **Post-Install Diagnostics:** Check `%SystemRoot%\Temp\AutoUltixed.log` for per-phase counters (`Provisioned`, `Installed`, `FOD`, `Services`, `start2.bin` byte size, `powercfg`/`gpupdate` exit codes) and any warnings.

</details>

---

### ⚖️ License & Support

* Licensed under the **MIT License**.
* Engineered by **Firever** — Creator of **[WinUltix](https://github.com/Firever-ultix/WinUltix)** and the **Ultix** Windows optimization ecosystem.
* AutoUltixed is—and will always remain—100% free, open-source, and ad-free. If it saved you time on your fresh Windows install, you can buy me a coffee:

👉 **<https://buymeacoffee.com/firever>**