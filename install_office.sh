#!/usr/bin/env bash
# Path: ./install_office.sh
# Automated Microsoft Office 2024 Pro Plus installer on Kali Linux / Debian / Ubuntu via Wine.
#
# Source Path Notes (Windows -> Linux):
#   If your Office package lives on Windows at:
#     C:\Users\<user>\Downloads\_igetintopc.com_Microsoft_Office_2019-2024_Pro_Plus_2026_x64
#   copy it to Linux (e.g., ~/office_source) or reference a mounted Windows/WSL path:
#     ./install_office.sh --source ~/office_source
#     ./install_office.sh --source /mnt/c/Users/<user>/Downloads/<office_folder>
#     ./install_office.sh --source ~/Downloads/Office2024.iso

set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration & Defaults
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CALLER_PWD="$(pwd)"
WINEPREFIX="${WINEPREFIX:-$HOME/.wine-office2024}"
WINEARCH="win64"
REPO_REMOTE_URL="https://github.com/Pawas44/Microsoft-Office-for-Linux.git"
COMMIT_MESSAGE="Initial Office 2024 Installer"

SOURCE_PATH=""
RESOLVED_SOURCE_DIR=""
ODT_EXE=""
OFFICE_LANG="en-us"
SELECTED_APPS="Word,Excel,PowerPoint"
PIDKEY=""
KMS_HOST=""
SKIP_DEPS=0
SKIP_CLEANUP=0
SKIP_GIT=0
DRY_RUN=0

STAGING_DIR=""

# ---------------------------------------------------------------------------
# Logging & Helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
log_ok()    { printf "${GREEN}[OK]${NC} %s\n" "$*"; }
log_warn()  { printf "${YELLOW}[WARN]${NC} %s\n" "$*" >&2; }
log_err()   { printf "${RED}[ERR]${NC} %s\n" "$*" >&2; }
die()       { log_err "$*"; exit 1; }

cleanup_temp() {
  if [[ -n "${STAGING_DIR:-}" && -d "$STAGING_DIR" ]]; then
    log_info "Cleaning temporary staging directory: $STAGING_DIR"
    rm -rf "$STAGING_DIR"
  fi
}
trap cleanup_temp EXIT

run_cmd() {
  if (( DRY_RUN )); then
    printf '[DRY-RUN] %q' "$1"
    shift
    for arg in "$@"; do
      printf ' %q' "$arg"
    done
    printf '\n'
    return 0
  fi
  "$@"
}

usage() {
  cat <<'EOF'
Usage: ./install_office.sh [OPTIONS]

Automates source validation, ISO extraction, Wine setup, Office cleanup,
ODT configuration/installation, legitimate ospp.vbs licensing, and GitHub push.

Options:
  --source PATH       Path to extracted Office folder or .iso file
                      (default: current dir, ~/office_source, or interactive prompt)
  --prefix PATH       Wine prefix directory (default: ~/.wine-office2024)
  --apps LIST         Comma-separated apps to keep (default: Word,Excel,PowerPoint)
  --lang CODE         Office language ID (default: en-us)
  --pidkey KEY        Legitimate 25-character MAK/Retail product key
  --kms-host HOST     Legitimate KMS server hostname for volume activation
  --skip-deps         Skip apt package and winetricks installation
  --skip-cleanup      Skip Phase 2 Wine registry/Office cleanup
  --skip-git          Skip Phase 5 GitHub repository initialization and push
  --dry-run           Print mutating commands without executing them
  -h, --help          Show this help message
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --prefix)       WINEPREFIX="${2:?Missing path for --prefix}"; shift 2 ;;
      --source)       SOURCE_PATH="${2:?Missing path for --source}"; shift 2 ;;
      --apps)         SELECTED_APPS="${2:?Missing list for --apps}"; shift 2 ;;
      --lang)         OFFICE_LANG="${2:?Missing language for --lang}"; shift 2 ;;
      --pidkey)       PIDKEY="${2:?Missing key for --pidkey}"; shift 2 ;;
      --kms-host)     KMS_HOST="${2:?Missing host for --kms-host}"; shift 2 ;;
      --skip-deps)    SKIP_DEPS=1; shift ;;
      --skip-cleanup) SKIP_CLEANUP=1; shift ;;
      --skip-git)     SKIP_GIT=1; shift ;;
      --dry-run)      DRY_RUN=1; shift ;;
      -h|--help)      usage; exit 0 ;;
      *)              die "Unknown option: $1 (use --help)" ;;
    esac
  done
}

# ---------------------------------------------------------------------------
# Source Validation, ISO Extraction & Recursive ODT Search
# ---------------------------------------------------------------------------
find_odt_executable() {
  local search_dir="$1"
  find "$search_dir" -type f \( -iname "setup.exe" -o -iname "odt.exe" \) 2>/dev/null | head -n 1 || true
}

resolve_source_input() {
  # If --source was omitted, check current directory first, then ~/office_source,
  # or prompt the user interactively before running long Wine installations.
  if [[ -z "$SOURCE_PATH" ]]; then
    local cwd_odt
    cwd_odt="$(find_odt_executable "$CALLER_PWD")"
    if [[ -n "$cwd_odt" ]]; then
      SOURCE_PATH="$CALLER_PWD"
    elif [[ -d "$HOME/office_source" ]]; then
      SOURCE_PATH="$HOME/office_source"
    elif [[ -t 0 ]]; then
      read -r -p "Enter path to Office source folder or .iso [${CALLER_PWD}]: " SOURCE_PATH
      SOURCE_PATH="${SOURCE_PATH:-$CALLER_PWD}"
    else
      SOURCE_PATH="$CALLER_PWD"
    fi
  fi

  # Expand leading tilde if supplied via interactive read
  SOURCE_PATH="${SOURCE_PATH/#\~/$HOME}"

  # Verify the provided source path exists (either directory or .iso file)
  if [[ "${SOURCE_PATH,,}" == *.iso ]]; then
    if [[ ! -f "$SOURCE_PATH" ]]; then
      printf 'Error: Source directory %s does not exist. Please provide the correct path using --source.\n' "$SOURCE_PATH" >&2
      exit 1
    fi
    log_info "ISO source detected: $SOURCE_PATH"
  else
    if [[ ! -d "$SOURCE_PATH" ]]; then
      printf 'Error: Source directory %s does not exist. Please provide the correct path using --source.\n' "$SOURCE_PATH" >&2
      exit 1
    fi
    RESOLVED_SOURCE_DIR="$(cd "$SOURCE_PATH" && pwd)"
    log_info "Verified source directory: $RESOLVED_SOURCE_DIR"

    if (( ! DRY_RUN )); then
      ODT_EXE="$(find_odt_executable "$RESOLVED_SOURCE_DIR")"
      if [[ -z "$ODT_EXE" ]]; then
        printf 'Could not find setup.exe in the source directory.\n' >&2
        exit 1
      fi
      log_info "Located ODT executable: $ODT_EXE"
    else
      ODT_EXE="$(find_odt_executable "$RESOLVED_SOURCE_DIR")"
      ODT_EXE="${ODT_EXE:-$RESOLVED_SOURCE_DIR/setup.exe}"
    fi
  fi
}

prepare_iso_source_if_needed() {
  if [[ "${SOURCE_PATH,,}" != *.iso ]]; then
    return 0
  fi

  if (( ! DRY_RUN )) && ! command -v 7z >/dev/null 2>&1; then
    die "7z (p7zip-full) is required to extract ISO files."
  fi

  STAGING_DIR="$(mktemp -d -t office2024-iso-XXXXXX)"
  log_info "Extracting ISO '$SOURCE_PATH' into staging directory '$STAGING_DIR'..."
  run_cmd 7z x -y "-o$STAGING_DIR" "$SOURCE_PATH" >/dev/null
  RESOLVED_SOURCE_DIR="$STAGING_DIR"

  if (( ! DRY_RUN )); then
    ODT_EXE="$(find_odt_executable "$RESOLVED_SOURCE_DIR")"
    if [[ -z "$ODT_EXE" ]]; then
      printf 'Could not find setup.exe in the source directory.\n' >&2
      exit 1
    fi
    log_info "Located ODT executable after ISO extraction: $ODT_EXE"
  else
    ODT_EXE="$RESOLVED_SOURCE_DIR/setup.exe"
  fi
}

# ---------------------------------------------------------------------------
# Phase 1: Environment Setup
# ---------------------------------------------------------------------------
phase1_environment_setup() {
  log_info "=== Phase 1: Environment Setup ==="

  if [[ -r /etc/os-release ]]; then
    local distro_name
    distro_name="$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-${ID:-Linux}}")"
    log_info "Detected OS: $distro_name"
  fi

  if (( ! SKIP_DEPS )); then
    if ! command -v apt-get >/dev/null 2>&1; then
      die "apt-get not found. Install wine/winetricks/7z manually and re-run with --skip-deps."
    fi

    log_info "Ensuring 32-bit multiarch support (i386) and installing Wine/Winetricks..."
    run_cmd sudo dpkg --add-architecture i386
    run_cmd sudo apt-get update

    local pkgs=(wine winetricks cabextract curl git openssh-client)
    if apt-cache show 7zip >/dev/null 2>&1; then
      pkgs+=(7zip)
    else
      pkgs+=(p7zip-full)
    fi
    if apt-cache show wine64 >/dev/null 2>&1; then
      pkgs+=(wine64)
    fi
    if apt-cache show wine32 >/dev/null 2>&1; then
      pkgs+=(wine32)
    fi
    run_cmd sudo apt-get install -y "${pkgs[@]}"
  else
    log_warn "Skipping apt/winetricks installation (--skip-deps)."
  fi

  for bin in wine winetricks git; do
    if (( ! DRY_RUN )) && ! command -v "$bin" >/dev/null 2>&1; then
      die "Required command '$bin' is missing."
    fi
  done

  export WINEPREFIX
  export WINEARCH

  log_info "Initializing 64-bit Wine prefix at: $WINEPREFIX"
  if [[ ! -d "$WINEPREFIX" ]]; then
    run_cmd mkdir -p "$WINEPREFIX"
    run_cmd env WINEPREFIX="$WINEPREFIX" WINEARCH="$WINEARCH" wineboot --init
    run_cmd env WINEPREFIX="$WINEPREFIX" wineserver -w
  else
    log_info "Existing Wine prefix detected at $WINEPREFIX."
  fi

  if (( ! SKIP_DEPS )); then
    log_info "Configuring Windows 10 target and installing vcrun2019 + dotnet48 via winetricks..."
    log_warn "dotnet48 installation under Wine can take several minutes."
    run_cmd env WINEPREFIX="$WINEPREFIX" WINEARCH="$WINEARCH" winetricks -q win10
    run_cmd env WINEPREFIX="$WINEPREFIX" WINEARCH="$WINEARCH" winetricks -q vcrun2019
    run_cmd env WINEPREFIX="$WINEPREFIX" WINEARCH="$WINEARCH" winetricks -q dotnet48
  fi

  log_ok "Phase 1 complete."
}

# ---------------------------------------------------------------------------
# Phase 2: Cleanup Existing Office Installations
# ---------------------------------------------------------------------------
phase2_cleanup() {
  log_info "=== Phase 2: Existing Office Cleanup ==="

  if (( SKIP_CLEANUP )); then
    log_warn "Skipping Phase 2 cleanup (--skip-cleanup)."
    return 0
  fi

  run_cmd env WINEPREFIX="$WINEPREFIX" wine taskkill /F /IM OfficeClickToRun.exe >/dev/null 2>&1 || true
  run_cmd env WINEPREFIX="$WINEPREFIX" wine taskkill /F /IM winword.exe >/dev/null 2>&1 || true
  run_cmd env WINEPREFIX="$WINEPREFIX" wine taskkill /F /IM excel.exe >/dev/null 2>&1 || true

  local c2r_exe="$WINEPREFIX/drive_c/Program Files/Common Files/Microsoft Shared/ClickToRun/OfficeClickToRun.exe"
  if [[ -f "$c2r_exe" ]]; then
    log_info "Found existing OfficeClickToRun.exe; invoking silent uninstall..."
    run_cmd env WINEPREFIX="$WINEPREFIX" wine "$c2r_exe" \
      scenario=install scenariosubtype=ARP sourcetype=None \
      productstoremove=AllProducts DisplayLevel=False ForceAppShutdown=True || true
    run_cmd env WINEPREFIX="$WINEPREFIX" wineserver -w || true
  fi

  local reg_keys=(
    'HKCU\Software\Microsoft\Office'
    'HKLM\Software\Microsoft\Office'
    'HKLM\Software\WOW6432Node\Microsoft\Office'
    'HKLM\Software\Microsoft\Office\ClickToRun'
    'HKLM\Software\Microsoft\AppVISV'
  )

  for key in "${reg_keys[@]}"; do
    if (( DRY_RUN )); then
      run_cmd env WINEPREFIX="$WINEPREFIX" wine reg.exe delete "$key" /f
    elif env WINEPREFIX="$WINEPREFIX" wine reg.exe query "$key" >/dev/null 2>&1; then
      log_info "Deleting Wine registry key: $key"
      env WINEPREFIX="$WINEPREFIX" wine reg.exe delete "$key" /f >/dev/null 2>&1 || true
    fi
  done

  if (( ! DRY_RUN )); then
    local uninstall_base='HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall'
    local found_keys
    found_keys="$(env WINEPREFIX="$WINEPREFIX" wine reg.exe query "$uninstall_base" 2>/dev/null | grep -E 'ProPlus|O365|Office16' | tr -d '\r' || true)"
    while IFS= read -r subkey; do
      [[ -n "$subkey" ]] || continue
      log_info "Removing stale uninstall registry entry: $subkey"
      env WINEPREFIX="$WINEPREFIX" wine reg.exe delete "$subkey" /f >/dev/null 2>&1 || true
    done <<< "$found_keys"
  fi

  log_ok "Phase 2 complete."
}

# ---------------------------------------------------------------------------
# Phase 3: ODT XML Generation & Installation
# ---------------------------------------------------------------------------
prompt_app_selection() {
  if [[ -t 0 && "$SELECTED_APPS" == "Word,Excel,PowerPoint" ]]; then
    printf '\nAvailable apps: Word, Excel, PowerPoint, Outlook, Access, Publisher, OneNote, Teams, Lync\n'
    read -r -p "Enter comma-separated apps to install [${SELECTED_APPS}]: " user_apps
    if [[ -n "$user_apps" ]]; then
      SELECTED_APPS="$user_apps"
    fi
  fi
}

generate_configuration_xml() {
  local xml_path="$1"
  local local_source_win="$2"

  local all_exclude_candidates=(Access Bing Excel Groove Lync OneDrive OneNote Outlook PowerPoint Publisher Teams Word)
  local keep_upper=",${SELECTED_APPS^^},"
  keep_upper="${keep_upper// /}"

  local exclude_block=""
  for app in "${all_exclude_candidates[@]}"; do
    local app_upper="${app^^}"
    if [[ "$keep_upper" != *",$app_upper,"* ]]; then
      exclude_block+="      <ExcludeApp ID=\"${app}\" />"$'\n'
    fi
  done

  local pid_attr=""
  if [[ -n "$PIDKEY" ]]; then
    pid_attr=" PIDKEY=\"${PIDKEY}\""
  fi

  local src_attr=""
  if [[ -n "$local_source_win" ]]; then
    src_attr=" SourcePath=\"${local_source_win}\""
  fi

  log_info "Generating ODT configuration XML at: $xml_path"
  if (( DRY_RUN )); then
    log_info "[DRY-RUN] Would write ProPlus2024Volume configuration.xml keeping: $SELECTED_APPS"
    return 0
  fi

  cat > "$xml_path" <<EOF
<Configuration>
  <Add OfficeClientEdition="64" Channel="PerpetualVL2024"${src_attr}>
    <Product ID="ProPlus2024Volume"${pid_attr}>
      <Language ID="${OFFICE_LANG}" />
${exclude_block}    </Product>
  </Add>
  <RemoveMSI />
  <Display Level="Full" AcceptEULA="TRUE" />
  <Property Name="AUTOACTIVATE" Value="0" />
  <Updates Enabled="TRUE" />
</Configuration>
EOF
}

phase3_install_office() {
  log_info "=== Phase 3: Office 2024 Installation (ODT) ==="

  prompt_app_selection

  local odt_dir
  odt_dir="$(dirname "$ODT_EXE")"
  local config_xml="$odt_dir/configuration.generated.xml"

  local win_source=""
  if [[ -d "$odt_dir/Office/Data" ]]; then
    if (( ! DRY_RUN )); then
      win_source="$(env WINEPREFIX="$WINEPREFIX" winepath -w "$odt_dir" 2>/dev/null | tr -d '\r' || true)"
    fi
  fi

  generate_configuration_xml "$config_xml" "$win_source"

  local win_config_xml="$config_xml"
  if (( ! DRY_RUN )); then
    win_config_xml="$(env WINEPREFIX="$WINEPREFIX" winepath -w "$config_xml" | tr -d '\r')"
  fi

  log_info "Running ODT configure inside Wine prefix ($WINEPREFIX)..."
  log_warn "Note: Office 2024 Click-to-Run under vanilla Wine is experimental and may fail on RPC/WebView2 services."
  run_cmd env WINEPREFIX="$WINEPREFIX" WINEARCH="$WINEARCH" wine "$ODT_EXE" /configure "$win_config_xml"
  run_cmd env WINEPREFIX="$WINEPREFIX" wineserver -w

  log_ok "Phase 3 complete."
}

# ---------------------------------------------------------------------------
# Phase 4: Legitimate Licensing via ospp.vbs
# ---------------------------------------------------------------------------
locate_ospp_vbs() {
  for candidate in \
    "$WINEPREFIX/drive_c/Program Files/Microsoft Office/Office16/ospp.vbs" \
    "$WINEPREFIX/drive_c/Program Files/Microsoft Office/root/Office16/ospp.vbs" \
    "$WINEPREFIX/drive_c/Program Files (x86)/Microsoft Office/Office16/ospp.vbs"; do
    if [[ -f "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

activate_with_ospp() {
  local ospp_vbs="$1"
  local win_ospp
  win_ospp="$(env WINEPREFIX="$WINEPREFIX" winepath -w "$ospp_vbs" | tr -d '\r')"

  if [[ -n "$PIDKEY" ]]; then
    log_info "Installing provided product key via ospp.vbs..."
    run_cmd env WINEPREFIX="$WINEPREFIX" wine cscript.exe //Nologo "$win_ospp" /inpkey:"$PIDKEY"
  elif [[ -n "$KMS_HOST" ]]; then
    log_info "Configuring KMS host '$KMS_HOST' via ospp.vbs..."
    run_cmd env WINEPREFIX="$WINEPREFIX" wine cscript.exe //Nologo "$win_ospp" /sethst:"$KMS_HOST"
  else
    log_info "No --pidkey or --kms-host supplied; running ospp.vbs /act against any pre-configured key."
  fi

  run_cmd env WINEPREFIX="$WINEPREFIX" wine cscript.exe //Nologo "$win_ospp" /act || \
    log_warn "ospp.vbs /act returned a non-zero exit code; activate via Word -> File -> Account or verify MAK/KMS connectivity."

  if (( ! DRY_RUN )); then
    log_info "Current Office license status (/dstatus):"
    env WINEPREFIX="$WINEPREFIX" wine cscript.exe //Nologo "$win_ospp" /dstatus || true
  fi
}

phase4_licensing() {
  log_info "=== Phase 4: License Activation & Status (ospp.vbs) ==="

  local ospp_vbs=""
  ospp_vbs="$(locate_ospp_vbs || true)"

  if [[ -z "$ospp_vbs" ]]; then
    log_warn "ospp.vbs was not found in '$WINEPREFIX'. If ODT did not complete Click-to-Run deployment, finish setup or activate via File -> Account."
    return 0
  fi

  activate_with_ospp "$ospp_vbs"
  log_ok "Phase 4 complete."
}

# ---------------------------------------------------------------------------
# Phase 5: GitHub Integration
# ---------------------------------------------------------------------------
configure_git_identity() {
  local g_name g_email
  g_name="$(git config --get user.name || true)"
  g_email="$(git config --get user.email || true)"

  if [[ -z "$g_name" ]]; then
    if [[ -t 0 ]]; then
      read -r -p "Git user.name not set. Enter your name: " g_name
      [[ -n "$g_name" ]] && run_cmd git config user.name "$g_name"
    else
      die "Git user.name is not configured."
    fi
  fi

  if [[ -z "$g_email" ]]; then
    if [[ -t 0 ]]; then
      read -r -p "Git user.email not set. Enter your email: " g_email
      [[ -n "$g_email" ]] && run_cmd git config user.email "$g_email"
    else
      die "Git user.email is not configured."
    fi
  fi
}

phase5_github_integration() {
  log_info "=== Phase 5: GitHub Integration ==="

  if (( SKIP_GIT )); then
    log_warn "Skipping Phase 5 GitHub integration (--skip-git)."
    return 0
  fi

  cd "$SCRIPT_DIR"

  if [[ ! -d .git ]]; then
    log_info "Initializing Git repository..."
    run_cmd git init -b main
  fi

  configure_git_identity

  local tracked_files=(install_office.sh configuration.xml README.md .gitignore PLAN.md research_notes.md)
  local files_to_add=()
  for req_file in "${tracked_files[@]}"; do
    if [[ -f "$req_file" ]]; then
      files_to_add+=("$req_file")
    else
      log_warn "Expected project file '$req_file' not found in $SCRIPT_DIR."
    fi
  done

  if (( ${#files_to_add[@]} > 0 )); then
    run_cmd git add "${files_to_add[@]}"
  fi

  if (( ! DRY_RUN )) && ! git diff --cached --quiet; then
    run_cmd git commit -m "$COMMIT_MESSAGE"
  else
    log_info "No new staged changes to commit."
  fi

  if git remote get-url origin >/dev/null 2>&1; then
    run_cmd git remote set-url origin "$REPO_REMOTE_URL"
  else
    run_cmd git remote add origin "$REPO_REMOTE_URL"
  fi

  if ls "$HOME"/.ssh/id_*.pub >/dev/null 2>&1; then
    log_info "SSH public key found in ~/.ssh. Testing GitHub SSH handshake..."
    ssh -o BatchMode=yes -o ConnectTimeout=5 -T git@github.com 2>&1 || true
  else
    log_warn "No SSH public key found in ~/.ssh; HTTPS push will prompt for GitHub username + PAT."
  fi

  if [[ -t 0 ]]; then
    read -r -p "Push branch 'main' to '$REPO_REMOTE_URL'? [y/N]: " confirm_push
    if [[ "${confirm_push,,}" == "y" || "${confirm_push,,}" == "yes" ]]; then
      run_cmd git push -u origin main
      log_ok "Repository pushed to $REPO_REMOTE_URL"
    else
      log_info "Push skipped by user. Run 'git push -u origin main' when ready."
    fi
  else
    log_info "Non-interactive shell: run 'git push -u origin main' manually to publish."
  fi

  log_ok "Phase 5 complete."
}

# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------
main() {
  parse_args "$@"
  resolve_source_input
  phase1_environment_setup
  prepare_iso_source_if_needed
  phase2_cleanup
  phase3_install_office
  phase4_licensing
  phase5_github_integration
  log_ok "All phases completed."
}

main "$@"
