# Microsoft Office 2024 for Linux (Wine + ODT & WinApps VM Fallback)

Automated Linux toolkit for running **Microsoft Office 2024 Pro Plus** on **Kali Linux**, **Ubuntu**, **Debian**, **Fedora**, and **Arch Linux**:
1. **`install_office.sh`** — Sets up a 64-bit Wine prefix (`~/.wine-office2024`), installs Office runtime verbs (`corefonts`, `msxml6`, `riched20`, `gdiplus`, `vcrun2019`, `dotnet48`), validates/extracts your `.iso` or installer directory, generates `configuration.xml`, runs Microsoft's **Office Deployment Tool (ODT)**, creates Linux `.desktop` app menu launchers, and checks/applies legitimate licensing via `ospp.vbs`.
2. **`setup_winapps_host.sh`** — Sets up the reliable **KVM/QEMU + FreeRDP + WinApps** RemoteApp path when vanilla Wine hits `OfficeClickToRun.exe` or `WebView2` sign-in failures.

> **Licensing Notice:** This repository supports **legitimate licensing only** (valid MAK `PIDKEY`, organizational KMS host via `ospp.vbs`, or Microsoft account sign-in). License-bypass tools are intentionally excluded.

## Repository Structure

```text
Microsoft-Office-for-Linux/
├── install_office.sh      # Primary Wine + ODT installer & .desktop launcher generator
├── setup_winapps_host.sh  # Reliable KVM + FreeRDP + WinApps fallback host setup
├── configuration.xml      # Base ODT configuration template (64-bit Volume)
├── README.md              # Multi-distro setup guides, verification, and Git guide
├── .gitignore             # Excludes Wine prefixes, ISOs, binaries, temp files
├── .gitattributes         # Enforces LF line endings on .sh and .xml files
├── PLAN.md                # Build plan
└── research_notes.md      # Compatibility & ODT research findings
```

## Preparing Your Office Source Media

If your Office installer folder or `.iso` is on Windows (e.g., `C:\Users\<user>\Downloads\<office_folder>`):

- **Dual-boot / VM / separate Linux machine:** Copy the folder or `.iso` to `~/office_source` on Linux (via USB, `scp`, or shared VM folder).
- **WSL2 (Ubuntu / Kali on Windows):** Access it directly at `/mnt/c/Users/<user>/Downloads/<office_folder>` or copy it to `~/office_source` for faster I/O.

The source folder (or extracted `.iso`) must contain Microsoft's ODT binary (`setup.exe` or `odt.exe`).

---

## Option A: Direct Wine + ODT Setup (`install_office.sh`)

### 1. Kali Linux (Rolling)

```bash
git clone https://github.com/Pawas44/Microsoft-Office-for-Linux.git
cd Microsoft-Office-for-Linux
chmod +x install_office.sh setup_winapps_host.sh
./install_office.sh --source ~/office_source
```
`install_office.sh` automatically enables `i386` multiarch and installs `wine`, `wine64`/`wine32`, `winetricks`, `7zip` (or `p7zip-full`), `cabextract`, `curl`, `git`, and `xdg-utils`.

### 2. Ubuntu (22.04 LTS / 24.04 LTS / WSL)

Ensure `universe` is enabled if using Ubuntu 22.04/24.04:
```bash
sudo add-apt-repository -y universe
git clone https://github.com/Pawas44/Microsoft-Office-for-Linux.git
cd Microsoft-Office-for-Linux
chmod +x install_office.sh
./install_office.sh --source ~/office_source
```
- **Ubuntu 24.04+ note:** Uses `7zip` automatically (`p7zip-full` fallback on 22.04).
- **WSL note:** GUI installers (`setup.exe`, `WINWORD.EXE`) require **WSLg** (Windows 11) or an X server (`VcXsrv` / `DISPLAY`) on Windows 10.
- **Newer Wine (optional):** If distro Wine is below 8.0, install `winehq-staging` from `dl.winehq.org/wine-builds/ubuntu` and pass `--skip-deps` after installing `winetricks` and `7zip`.

### 3. Debian (12 Bookworm / 13 Trixie)

```bash
git clone https://github.com/Pawas44/Microsoft-Office-for-Linux.git
cd Microsoft-Office-for-Linux
chmod +x install_office.sh
./install_office.sh --source ~/office_source
```

### 4. Fedora / Arch Linux

`install_office.sh` detects `dnf` (Fedora) and `pacman` (Arch; enable `[multilib]` in `/etc/pacman.conf` first):
```bash
./install_office.sh --source ~/office_source
```

---

## Script Options (`install_office.sh`)

| Flag | Description | Default |
|---|---|---|
| `--source PATH` | Path to extracted Office folder or `.iso` | Current dir / `~/office_source` / prompt |
| `--prefix PATH` | Wine prefix directory | `~/.wine-office2024` |
| `--edition TYPE` | `volume` (`ProPlus2024Volume`) or `retail` (`ProPlus2024Retail`) | `volume` |
| `--apps LIST` | Comma-separated apps to keep | `Word,Excel,PowerPoint` |
| `--lang CODE` | Office language ID | `en-us` |
| `--pidkey KEY` | Valid 25-character MAK/Retail key | None |
| `--kms-host HOST` | Legitimate KMS server hostname | None |
| `--skip-deps` | Skip host package & `winetricks` setup | Off |
| `--skip-cleanup` | Skip Phase 2 Wine registry cleanup | Off |
| `--push-git` | Opt-in Phase 5 Git commit/push helper | Off |
| `--dry-run` | Print mutating commands without running | Off |

### Examples

```bash
# Dry-run check before changing anything
./install_office.sh --dry-run --source ~/office_source

# Volume License from ISO with a MAK key
./install_office.sh --source ~/Downloads/Office2024.iso --pidkey XXXXX-XXXXX-XXXXX-XXXXX-XXXXX

# Retail edition from unpacked folder
./install_office.sh --edition retail --source ~/office_source

# Volume License with organizational KMS host
./install_office.sh --source ~/office_source --kms-host kms.example.internal
```

## Verifying the Wine Installation

1. Launch Microsoft Word from your desktop app menu (**Microsoft Word 2024**) or terminal:
   ```bash
   WINEPREFIX="$HOME/.wine-office2024" wine "$HOME/.wine-office2024/drive_c/Program Files/Microsoft Office/root/Office16/WINWORD.EXE"
   ```
2. Inside Word, open **File → Account** to confirm the product name, build number, and license status.
3. Check Click-to-Run licensing status from the terminal:
   ```bash
   WINEPREFIX="$HOME/.wine-office2024" wine cscript.exe //Nologo "C:\Program Files\Microsoft Office\Office16\ospp.vbs" /dstatus
   ```

---

## Option B: Reliable KVM + FreeRDP + WinApps Setup (`setup_winapps_host.sh`)

Vanilla Wine often fails on Office 2024 Click-to-Run services (`OfficeClickToRun.exe`) and `WebView2` login flows. For 100% native Office 2024 stability with seamless Linux desktop windows and file-manager integration:

```bash
chmod +x setup_winapps_host.sh
./setup_winapps_host.sh
```
This checks `/dev/kvm`, installs QEMU/KVM + `virt-manager` + FreeRDP on Kali/Ubuntu/Debian/Fedora/Arch, clones `winapps-org/winapps` to `~/.local/share/winapps`, and writes a starter `~/.config/winapps/winapps.conf`.

## Pushing Changes to GitHub

```bash
git add install_office.sh setup_winapps_host.sh configuration.xml README.md .gitignore .gitattributes PLAN.md research_notes.md
git commit -m "Update Office 2024 Linux installer"
git push -u origin main
```
