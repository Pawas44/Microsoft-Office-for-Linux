#!/usr/bin/env bash
# Path: ./setup_winapps_host.sh
# Reliable Linux fallback for Microsoft Office 2024 using KVM/QEMU + FreeRDP + WinApps.
# Use this when vanilla Wine fails on Office 2024 Click-to-Run or WebView2 sign-in.

set -euo pipefail

WINAPPS_DIR="${WINAPPS_DIR:-$HOME/.local/share/winapps}"
WINAPPS_CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/winapps"
WINAPPS_CONF="$WINAPPS_CONF_DIR/winapps.conf"
DRY_RUN=0

BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info() { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
log_ok()   { printf "${GREEN}[OK]${NC} %s\n" "$*"; }
log_warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$*" >&2; }
die()      { printf "${RED}[ERR]${NC} %s\n" "$*" >&2; exit 1; }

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
Usage: ./setup_winapps_host.sh [--dry-run]

Prepares a Linux host (Kali/Ubuntu/Debian/Fedora/Arch) with KVM/QEMU, libvirt,
FreeRDP, and WinApps so Office 2024 inside a Windows VM integrates natively into
your Linux app launcher and file manager.
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run) DRY_RUN=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *)         die "Unknown option: $1" ;;
    esac
  done
}

check_kvm_support() {
  if [[ -e /dev/kvm ]]; then
    log_ok "Hardware virtualization device /dev/kvm is present."
  else
    log_warn "/dev/kvm not found. Enable Intel VT-x / AMD-V in BIOS/UEFI (or nested virtualization) for full speed."
  fi
}

install_vm_and_rdp_deps() {
  if command -v apt-get >/dev/null 2>&1; then
    log_info "Installing KVM, virt-manager, and FreeRDP via apt-get..."
    run_cmd sudo apt-get update
    local rdp_pkg="freerdp2-x11"
    if apt-cache show freerdp3-x11 >/dev/null 2>&1; then
      rdp_pkg="freerdp3-x11"
    fi
    run_cmd sudo apt-get install -y qemu-kvm libvirt-daemon-system libvirt-clients bridge-utils virt-manager "$rdp_pkg" git dialog
    run_cmd sudo systemctl enable --now libvirtd || true
  elif command -v dnf >/dev/null 2>&1; then
    log_info "Installing KVM, virt-manager, and FreeRDP via dnf..."
    run_cmd sudo dnf install -y @virtualization virt-manager freerdp git dialog
    run_cmd sudo systemctl enable --now libvirtd || true
  elif command -v pacman >/dev/null 2>&1; then
    log_info "Installing KVM, virt-manager, and FreeRDP via pacman..."
    run_cmd sudo pacman -S --needed --noconfirm qemu-desktop libvirt virt-manager freerdp git dialog dnsmasq
    run_cmd sudo systemctl enable --now libvirtd || true
  else
    die "Unsupported package manager. Install QEMU/KVM, libvirt, virt-manager, and FreeRDP manually."
  fi

  for grp in libvirt kvm; do
    if getent group "$grp" >/dev/null 2>&1; then
      run_cmd sudo usermod -aG "$grp" "$USER" || true
    fi
  done
}

setup_winapps_repo_and_config() {
  if [[ -d "$WINAPPS_DIR/.git" ]]; then
    log_info "Updating existing WinApps clone at $WINAPPS_DIR..."
    run_cmd git -C "$WINAPPS_DIR" pull --ff-only || true
  else
    log_info "Cloning winapps-org/winapps to $WINAPPS_DIR..."
    run_cmd mkdir -p "$(dirname "$WINAPPS_DIR")"
    run_cmd git clone https://github.com/winapps-org/winapps.git "$WINAPPS_DIR"
  fi

  if [[ ! -f "$WINAPPS_CONF" ]]; then
    run_cmd mkdir -p "$WINAPPS_CONF_DIR"
    if (( DRY_RUN )); then
      log_info "[DRY-RUN] Would create starter config at $WINAPPS_CONF"
    else
      cat > "$WINAPPS_CONF" <<'EOF'
# WinApps configuration (~/.config/winapps/winapps.conf)
# Update RDP_USER and RDP_PASS to match your Windows VM local account.
RDP_USER="office"
RDP_PASS="change-this-password"
# RDP_IP="192.168.122.x"   # Leave commented for KVM auto-detection if VM is named RDPWindows
WAFLAVOR="libvirt"
EOF
      chmod 600 "$WINAPPS_CONF"
      log_info "Created starter WinApps config: $WINAPPS_CONF"
    fi
  fi
}

main() {
  parse_args "$@"
  check_kvm_support
  install_vm_and_rdp_deps
  setup_winapps_repo_and_config

  log_ok "Host VM + WinApps setup complete."
  cat <<EOF

Next steps to launch native-integrated Office 2024 on Linux:
  1. Log out and back in (so new libvirt/kvm group memberships apply).
  2. Open 'virt-manager', create a Windows 10/11 Pro VM named 'RDPWindows',
     enable Remote Desktop inside Windows, and install Microsoft Office 2024.
  3. Apply WinApps RemoteApp registry entries inside the VM (see $WINAPPS_DIR/docs).
  4. Edit $WINAPPS_CONF with your Windows VM username/password.
  5. Follow the WinApps README in $WINAPPS_DIR to run its installer script.
EOF
}

main "$@"
