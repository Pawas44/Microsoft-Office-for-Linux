# Microsoft Office 2024 for Linux (Pure Wine + ODT)

Automated Linux Bash workflow for setting up a 64-bit Wine prefix (`~/.wine-office2024`), installing Office runtime libraries (`corefonts`, `msxml6`, `riched20`, `gdiplus`, `vcrun2019`, `dotnet48`), configuring Wine DLL overrides (`riched20`, `msxml6`, `gdiplus` -> `native,builtin`), validating/extracting `.iso` or folder media, running Microsoft's **Office Deployment Tool (ODT)**, generating Linux `.desktop` app menu launchers, and verifying/applying legitimate licensing via `ospp.vbs`.

> **Wine Compatibility Note:** Running modern Office 2024 Click-to-Run (`OfficeClickToRun.exe`) under Wine is experimental and depends heavily on your Wine build (`winehq-staging` 9.x/10.x+ works significantly better than older distro packages).

> **Licensing Notice:** This repository supports **legitimate licensing only** (valid MAK `PIDKEY`, organizational KMS host via `ospp.vbs`, or Microsoft account sign-in). License-bypass tools are intentionally excluded.

## Repository Structure

```text
Microsoft-Office-for-Linux/
├── install_office.sh   # Main pure-Wine ODT installer & .desktop launcher generator
├── configuration.xml   # Base ODT configuration template (64-bit Volume)
├── README.md           # Multi-distro Wine setup guides, verification, and Git guide
├── .gitignore          # Excludes Wine prefixes, ISOs, binaries, temp files
├── .gitattributes      # Enforces LF line endings on .sh and .xml files
├── PLAN.md             # Build plan
└── research_notes.md   # Wine compatibility & ODT research findings
```

## Preparing Your Office Source Media

If your Office installer folder or `.iso` is on Windows (e.g., `C:\Users\<user>\Downloads\<office_folder>`):

- **Linux desktop / dual-boot:** Copy the folder or `.iso` to `~/office_source` on Linux.
- **WSL2 (Ubuntu / Kali on Windows):** Access it directly at `/mnt/c/Users/<user>/Downloads/<office_folder>` or copy it to `~/office_source` for faster I/O.

The source folder (or extracted `.iso`) must contain Microsoft's ODT binary (`setup.exe` or `odt.exe`).

---

## Distribution-Specific Setup Guides

### 1. Kali Linux (Rolling)

```bash
git clone https://github.com/Pawas44/Microsoft-Office-for-Linux.git
cd Microsoft-Office-for-Linux
chmod +x install_office.sh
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

## Recommended: Upgrade to WineHQ Staging (Ubuntu / Debian / Kali)

If your distribution's default `wine` package is too old and ODT fails, install **WineHQ Staging** first and then run `./install_office.sh --skip-deps --source ~/office_source` (after installing `winetricks` and `7zip`):

```bash
sudo dpkg --add-architecture i386
sudo mkdir -p /etc/apt/keyrings
sudo wget -O /etc/apt/keyrings/winehq-archive.key https://dl.winehq.org/wine-builds/winehq.key
```

- **Ubuntu (`$(lsb_release -cs)` e.g. `noble`, `jammy`):**
  ```bash
  sudo wget -nc -P /etc/apt/sources.list.d/ "https://dl.winehq.org/wine-builds/ubuntu/dists/$(lsb_release -cs)/winehq-$(lsb_release -cs).sources"
  ```
- **Debian (`bookworm` / `trixie`):**
  ```bash
  sudo wget -nc -P /etc/apt/sources.list.d/ "https://dl.winehq.org/wine-builds/debian/dists/$(lsb_release -cs)/winehq-$(lsb_release -cs).sources"
  ```
- **Kali Linux (map to matching Debian base, e.g. `bookworm` or `trixie`):**
  ```bash
  echo "deb [signed-by=/etc/apt/keyrings/winehq-archive.key] https://dl.winehq.org/wine-builds/debian/ bookworm main" | sudo tee /etc/apt/sources.list.d/winehq.list
  ```
- **Install WineHQ Staging + helpers:**
  ```bash
  sudo apt-get update
  sudo apt-get install -y --install-recommends winehq-staging
  sudo apt-get install -y winetricks 7zip cabextract curl git xdg-utils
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

## Verifying the Installation

1. Launch Microsoft Word from your desktop app menu (**Microsoft Word 2024**) or terminal:
   ```bash
   WINEPREFIX="$HOME/.wine-office2024" WINEDLLOVERRIDES="riched20,msxml6,gdiplus=n,b" wine "$HOME/.wine-office2024/drive_c/Program Files/Microsoft Office/root/Office16/WINWORD.EXE"
   ```
2. Inside Word, open **File → Account** to confirm the product name, build number, and license status.
3. Check Click-to-Run licensing status from the terminal:
   ```bash
   WINEPREFIX="$HOME/.wine-office2024" wine cscript.exe //Nologo "C:\Program Files\Microsoft Office\Office16\ospp.vbs" /dstatus
   ```
