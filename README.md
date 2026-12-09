# Microsoft Office 2024 for Linux (Wine + ODT)

Automated Bash workflow for setting up a 64-bit Wine prefix (`~/.wine-office2024`), installing `.NET Framework 4.8` and `Visual C++ 2019`, cleaning stale Office registry keys, and deploying **Microsoft Office 2024 Pro Plus** via the official **Office Deployment Tool (ODT)** across Linux distributions (with first-class support for **Kali Linux**, **Ubuntu**, and **Debian**).

> **Compatibility Warning:** Running modern Office 2024 Click-to-Run (`OfficeClickToRun.exe`) directly under vanilla Wine is experimental and often fails due to Windows service/RPC and `WebView2` authentication limitations. If ODT or app startup fails in your Wine version, use a Windows 10/11 VM (KVM/QEMU or VirtualBox) with **WinApps** / FreeRDP RemoteApp for seamless Linux desktop integration.

> **Licensing Notice:** This repository supports **legitimate licensing only** (valid MAK `PIDKEY`, organizational KMS host via `ospp.vbs`, or Microsoft account sign-in). License-bypass scripts/hooks (e.g., `Activator.cmd` / Ohook) are intentionally excluded.

## Repository Structure

```text
Microsoft-Office-for-Linux/
├── install_office.sh   # Main automated installer & GitHub publisher
├── configuration.xml   # Base ODT configuration template (64-bit Volume)
├── README.md           # Distro setup guides, verification, and Git instructions
├── .gitignore          # Excludes Wine prefixes, ISOs, binaries, temp files
├── PLAN.md             # Build plan
└── research_notes.md   # Compatibility & ODT research findings
```

## Preparing Your Office Source Media

If your Office installer folder or `.iso` is on Windows (for example, `C:\Users\<user>\Downloads\<office_folder>`):

- **Dual-boot / VM / separate Linux machine:** Copy the folder or `.iso` to `~/office_source` on Linux (via USB, `scp`, or shared VM folder).
- **WSL2 (Ubuntu / Kali on Windows):** Access it directly at `/mnt/c/Users/<user>/Downloads/<office_folder>` or copy it to `~/office_source` for faster I/O.

The folder (or extracted `.iso`) must contain Microsoft's ODT binary (`setup.exe` or `odt.exe`).

---

## Distribution-Specific Setup Guides

### 1. Kali Linux (Rolling)

Kali uses Debian Testing-aligned packages and disables `i386` multiarch by default.

1. Enable 32-bit multiarch and install prerequisites (or let `install_office.sh` run this in Phase 1):
   ```bash
   sudo dpkg --add-architecture i386
   sudo apt-get update
   sudo apt-get install -y wine wine64 wine32 winetricks 7zip cabextract curl git openssh-client
   ```
   *(If your Kali snapshot uses `p7zip-full` instead of `7zip`, `install_office.sh` detects the available package automatically.)*
2. Clone the repository and run the installer:
   ```bash
   git clone https://github.com/Pawas44/Microsoft-Office-for-Linux.git
   cd Microsoft-Office-for-Linux
   chmod +x install_office.sh
   ./install_office.sh --source ~/office_source --skip-git
   ```

### 2. Ubuntu (22.04 LTS / 24.04 LTS / WSL)

Ubuntu 24.04 LTS replaces `p7zip-full` with `7zip` (with `p7zip-full` as a transitional package), and requires `universe` enabled for `winetricks`.

1. Ensure `universe` and `i386` multiarch are enabled:
   ```bash
   sudo add-apt-repository -y universe
   sudo dpkg --add-architecture i386
   sudo apt-get update
   sudo apt-get install -y wine winetricks 7zip cabextract curl git openssh-client
   ```
   *(On Ubuntu 22.04, replace `7zip` with `p7zip-full` if installing manually; `install_office.sh` handles both automatically.)*
2. Run the installer (or pass an `.iso` path, which `install_office.sh` extracts with `7z`):
   ```bash
   chmod +x install_office.sh
   ./install_office.sh --source ~/office_source --skip-git
   ```
   - **WSL note:** GUI installers (`setup.exe`, `WINWORD.EXE`) require **WSLg** (Windows 11) or an X server (`VcXsrv` / `DISPLAY`) on Windows 10.
   - **Newer Wine (optional):** If Ubuntu's repo Wine is too old, install `winehq-staging` from WineHQ (`dl.winehq.org/wine-builds/ubuntu`) and re-run with `--skip-deps` after installing `winetricks` and `7zip`.

### 3. Debian (12 Bookworm / 13 Trixie)

1. Enable `i386` multiarch and install packages:
   ```bash
   sudo dpkg --add-architecture i386
   sudo apt-get update
   sudo apt-get install -y wine wine64 wine32 winetricks p7zip-full cabextract curl git openssh-client
   ```
   *(Use `7zip` on Debian 13 Trixie if `p7zip-full` is transitional.)*
2. Run the installer:
   ```bash
   chmod +x install_office.sh
   ./install_office.sh --source ~/office_source --skip-git
   ```

### 4. Fedora / Arch Linux (Manual Dependencies + `--skip-deps`)

Because Phase 1 uses `apt-get`, install Wine and tools with your distro's package manager first, then pass `--skip-deps`:

- **Fedora:**
  ```bash
  sudo dnf install -y wine winetricks p7zip p7zip-plugins cabextract curl git openssh-clients
  ```
- **Arch Linux** *(ensure `[multilib]` is enabled in `/etc/pacman.conf`)*:
  ```bash
  sudo pacman -S --needed wine winetricks p7zip cabextract curl git openssh
  ```
- **Prepare prefix & run `install_office.sh`:**
  ```bash
  WINEPREFIX="$HOME/.wine-office2024" WINEARCH=win64 wineboot --init
  WINEPREFIX="$HOME/.wine-office2024" winetricks -q win10 vcrun2019 dotnet48
  chmod +x install_office.sh
  ./install_office.sh --skip-deps --source ~/office_source --skip-git
  ```

---

## Script Options

| Flag | Description | Default |
|---|---|---|
| `--source PATH` | Path to extracted Office folder or `.iso` | Current dir / `~/office_source` / prompt |
| `--prefix PATH` | Wine prefix directory | `~/.wine-office2024` |
| `--apps LIST` | Comma-separated apps to keep | `Word,Excel,PowerPoint` |
| `--lang CODE` | Office language ID | `en-us` |
| `--pidkey KEY` | Valid 25-character MAK/Retail key | None |
| `--kms-host HOST` | Legitimate KMS server hostname | None |
| `--skip-deps` | Skip `apt` & `winetricks` setup | Off |
| `--skip-cleanup` | Skip Phase 2 Wine registry cleanup | Off |
| `--skip-git` | Skip Phase 5 Git commit/push helper | Off |
| `--dry-run` | Print mutating commands without running | Off |

### Examples

```bash
# Dry-run check before changing anything
./install_office.sh --dry-run --source ~/office_source --skip-git

# Install from an ISO with a MAK key
./install_office.sh --source ~/Downloads/Office2024.iso --pidkey XXXXX-XXXXX-XXXXX-XXXXX-XXXXX --skip-git

# Install with an organizational KMS server
./install_office.sh --source ~/office_source --kms-host kms.example.internal --skip-git
```

## Verifying the Installation

1. Launch Microsoft Word from the dedicated Wine prefix:
   ```bash
   WINEPREFIX="$HOME/.wine-office2024" wine "$HOME/.wine-office2024/drive_c/Program Files/Microsoft Office/root/Office16/WINWORD.EXE"
   ```
2. Inside Word, open **File → Account** to confirm the product name, build number, and license status.
3. Check Click-to-Run licensing status from the terminal:
   ```bash
   WINEPREFIX="$HOME/.wine-office2024" wine cscript.exe //Nologo "C:\Program Files\Microsoft Office\Office16\ospp.vbs" /dstatus
   ```

## Fallback If Vanilla Wine Fails

If `OfficeClickToRun.exe` crashes or modern sign-in dialogs fail under your distro's Wine version:
1. Run a lightweight Windows 10/11 VM in **KVM/QEMU (`virt-manager`)** or **VirtualBox**.
2. Pair it with **WinApps** / FreeRDP RemoteApp to launch Word/Excel/PowerPoint directly from your Kali or Ubuntu desktop menu.

## Pushing to GitHub

`.gitignore` excludes `.wine-office2024/`, `.iso`/`.exe`/`.cab` binaries, extracted `Office/` media, and `configuration.generated.xml`.

```bash
git init -b main
git add install_office.sh configuration.xml README.md .gitignore PLAN.md research_notes.md
git commit -m "Initial Office 2024 Installer"
git remote add origin https://github.com/Pawas44/Microsoft-Office-for-Linux.git
git push -u origin main
```
