# ⚡ AutoUltixed — Ultimate AutoUnattend for Gaming Machines

**AutoUltixed** is a high-performance, Lite-Touch Installation (LTI) deployment ecosystem for Windows 10 and Windows 11. It is designed to strip away OS bloatware, aggressive telemetry, and background latency drivers *before* you even reach the desktop.

> **Part of the Ultix Universe:** AutoUltixed is the deployment sibling to **[WinUltix Pro](https://github.com/Firever-ultix)**. While WinUltix Pro optimizes existing Windows installations, AutoUltixed bakes those same hardcore optimizations directly into your OS installation process out-of-the-box.
> 
> *Note: A lightweight **Office/Productivity Edition** of AutoUltixed is currently in development for enterprise and work environments.*

---

## 🎯 Why AutoUltixed? (Lite-Touch Philosophy)

Standard "Zero-Touch" scripts often force an automated disk wipe and lock you into a specific Windows language or edition. **AutoUltixed is built differently:**
* **You control the disk:** It pauses at the partition screen so you never accidentally wipe the wrong drive.
* **You control the edition:** Compatible with both **Windows 11/10 Home and Pro**.
* **You control the user profile:** No hardcoded usernames! AutoUltixed automatically bypasses online Microsoft Account requirements (`BypassNRO`) and prompts you to type your own custom local account name during OOBE.
* **Zero-Day Debloat:** Everything else BypassNRO, Appx stripping, kernel tweaks, and network latency tuning—is 100% automated during the `specialize` and `OOBE` deployment passes.

---

## 🛠️ Under the Hood (Optimization Phases)

AutoUltixed executes a multi-stage deployment pipeline using elevated `NT AUTHORITY\SYSTEM` privileges (`System_Prep.ps1`), administrative OOBE commands (`User_Setup.ps1`), and direct registry injections (`tweaki.reg`).

+-----------------------------------------------------------------------------+
|                      AUTOULTIXED DEPLOYMENT PIPELINE                        |
+----------------------------------+------------------------------------------+
| PHASE (PASS)                     | ACTION EXECUTED                          |
+----------------------------------+------------------------------------------+
| 1. PE / Setup                    | • Accept Eula                            |
|                                  | • Manualy choose language                |
|                                  | • Optional OEM BIOS override (ei.cfg)    |
|                                  | • Manualy choose drive for installation  |
+----------------------------------+------------------------------------------+
| 2. Specialize (SYSTEM God-Mode)  | • Pre-emptive OneDrive kill              |
|                                  | • Provisioned Appx Debloating            |
|                                  | • Orphaned Framework Cleanup             |
|                                  | • Features on Demand (FOD) stripping     |
|                                  | • Kernel Services hard disable           |
|                                  | • Scheduled Tasks pacification           |
+----------------------------------+------------------------------------------+
| 3. OOBE (Admin User Setup)       | • Custom Local Account prompt (BypassNRO)|
|                                  | • TCP/IP Nagle's Algorithm disable       |
|                                  | • Power & Hibernation optimization       |
|                                  | • Registry privacy & Edge quarantine     |
|                                  | • Clean Start Menu layout reset          |
+----------------------------------+------------------------------------------+

### 1. Pre-Emptive OneDrive Neutralization
Instead of waiting for OneDrive to install and then uninstalling it, AutoUltixed mounts the hidden `Default User` registry hive (`NTUSER.DAT`) and destroys the OneDrive setup trigger. **OneDrive never installs, zeroing out wasted RAM and CPU cycles.**

### 2. Aggressive (Game-Safe) Appx Debloating
Removes pre-installed bloatware, OEM junk (McAfee, Lenovo, Dell, HP), and sponsored placeholders directly from the Windows installation image.
* *Game-Safe Guarantee:* Critical multiplayer login frameworks (`XboxGameCallableUI` and `XboxIdentityProvider`) are strictly preserved so Steam and Game Pass titles work flawlessly.

### 3. Orphaned Framework Garbage Collection
When 40+ default apps are stripped from an image, they leave behind unused UWP dependency frameworks. AutoUltixed automatically scans and purges these orphaned libraries while protecting core UI components (`Microsoft.UI.Xaml`, `VCLibs`).

### 4. Kernel Services & Scheduled Tasks Lockdown
Hard-disables over 30 background services and 12 scheduled task paths at the registry level, targeting:
* **Telemetry & Diagnostics:** `DiagTrack`, `DPS`, `Customer Experience Improvement Program`.
* **AI & Background Scraping:** Windows AI (`Recall`, `ClickToDo`), background usage reporting.
* **Unnecessary Hardware Overheads:** Print Spooler, Fax, Biometrics, and offline Maps.

### 5. Network Latency Tuning (Ping Optimizer)
Modifies TCP/IP stack parameters across all active network adapters by disabling **Nagle's Algorithm** (`TcpAckFrequency = 1` and `TCPNoDelay = 1`). This eliminates small-packet queuing, reducing latency in competitive multiplayer games.

### 6. Edge Quarantine & Privacy Shield
Injects global MDM/GPO privacy policies that disable Windows advertising IDs, Cortana, implicit inking data harvesting, and background startup boost for Microsoft Edge.

### 7. Clean Start Menu Layout Reset
Purges default Start Menu database caches (`start.bin` / `start2.bin`) in `LocalState` and restarts the Windows Shell, greeting you with a responsive, clutter-free Start Menu.

---

## 🚀 Installation & Usage Guide

### Step 1: Create a Bootable Windows USB
1. Download your official Windows 10 or Windows 11 ISO from Microsoft.
2. Flash the ISO to a USB flash drive using [Rufus](https://rufus.ie/) or the Windows Media Creation Tool.
   * *Note: If using Rufus, you can uncheck Rufus's built-in unattended tweaks, as AutoUltixed handles everything natively.*

### Step 2: Copy AutoUltixed Files
Copy the contents of this repository directly to the **root** of your bootable USB flash drive:

USB_DRIVE:\
├── sources\
├── Scripts\
│   ├── System_Prep.ps1
│   ├── User_Setup.ps1
│   └── tweaki.reg
├── autounattend.xml               <-- MUST be in the root directory!
└── ... (other Windows installation files)

### Step 3: Boot & Install
1. Boot from the USB drive on your target machine.
2. Select your target disk/partition and optionally choose Win version(home, pro etc.) 
3. Sit back. Windows will install, execute the SYSTEM prep pass, bypass online Microsoft account requirements (BypassNRO), apply all performance tweaks, and land directly on your optimized desktop.

## 💡 Pro Tip: Overriding BIOS OEM Keys (ei.cfg)
If you are installing Windows on a laptop or pre-built PC (Dell, Lenovo, HP), the Windows installer may automatically detect the embedded Windows Home license key in your motherboard's BIOS and lock you out of selecting Windows Pro.

To bypass your motherboard's BIOS key and unlock the full Windows Edition selection menu:
1. Navigate to the /Optional/ folder in this repository.
2. Copy the ei.cfg file.
3. Paste it into the \sources\ folder on your bootable USB drive (USB_DRIVE:\sources\ei.cfg).
4. Boot the installer—you will now be able to choose between Home, Pro, and Education editions freely.

## 🛡️ Compatibility & Safety
Windows Editions: Fully tested on Windows 11 (25H2) and Windows 10 (22H2) — Home and Pro.
Anti-Cheat Safe: Does not modify core NTFS kernel structures, hypervisor security signatures, or secure boot files. 100% compatible with Vanguard, EasyAntiCheat, and Ricochet.
Reversible Changes: Services and registry tweaks can be managed or reverted using WinUltix Pro.

## 👨‍💻 Author & Ecosystem

Developed by Firever — Creator of WinUltix Pro and the Ultix system optimization ecosystem.

### Coffee
project is, and will be, free of charge. Instead, if you like it, you can buy me a coffee.
buymeacoffee.com/firever
Thank you!