#!/usr/bin/env bash
# =============================================================================
# Automated Post-Install Script for CachyOS (GNOME - English USA)
# Repo: https://github.com/Tbpee/cachyos-setup
#
# Run as your regular user (DO NOT use sudo) inside an active GNOME session.
# Optional machine-specific configs live in ~/.config/cachyos-local/
# (see examples/ in this repository):
#   - ~/.config/cachyos-local/fstab.local
#   - ~/.config/cachyos-local/nextdns.conf
#   - ~/.config/cachyos-local/network.env
#   - ~/.config/cachyos-local/gpu.env
#
# Error/warning log: ~/Documents/Logs/post_install_errors_YYYYMMDD_HHMMSS.log
# =============================================================================

set -uo pipefail

# ---------------------------
# CONFIGURABLE VARIABLES
# ---------------------------
REPO_URL="https://github.com/Tbpee/cachyos-setup.git"
LOCAL_CFG_DIR="${LOCAL_CFG_DIR:-$HOME/.config/cachyos-local}"
FSTAB_LOCAL_FILE="$LOCAL_CFG_DIR/fstab.local"
NEXTDNS_FILE="$LOCAL_CFG_DIR/nextdns.conf"
NETWORK_ENV_FILE="$LOCAL_CFG_DIR/network.env"
GPU_ENV_FILE="$LOCAL_CFG_DIR/gpu.env"

# Network values (loaded safely from $NETWORK_ENV_FILE; empty = keep DHCP)
STATIC_IP=""
STATIC_PREFIX=""
STATIC_GATEWAY=""
LAN_SUBNET=""

# GPU compute overrides (loaded safely from $GPU_ENV_FILE; defaults = auto)
GPU_COMPUTE_STACK="${GPU_COMPUTE_STACK:-auto}"
HSA_OVERRIDE_CFG="${HSA_OVERRIDE_GFX_VERSION:-auto}"

# Night Light color temperature (2700 K: balanced circadian comfort & color accuracy)
NIGHT_LIGHT_TEMP="2700"

# Official pacman packages (cachyos / core / extra / multilib)
# - GPU compute SDKs (ROCm or CUDA) are installed dynamically in Section 7.
# - mangohud is pulled automatically as a dependency of goverlay.
# - nvtop is pulled automatically as a dependency of mission-center.
# - opencode is pulled automatically as a dependency of opencode-desktop.
PACMAN_PACKAGES=(
    # Base & maintenance utilities
    base-devel
    git
    curl
    ncdu
    pacman-contrib                      # Provides paccache & pacdiff (used by update-all)
    tealdeer                            # Fast Rust tldr client
    fwupd                               # UEFI/NVMe firmware update checker (fwupdmgr)
    nautilus-python
    papirus-icon-theme
    fuse2

    # Fonts from extra
    ttf-roboto
    ttf-montserrat

    # GTK / menus / archives / system tools / official GNOME extensions
    appmenu-gtk-module
    libdbusmenu-glib
    android-tools
    unrar
    gparted
    bleachbit
    gnome-calculator
    gnome-text-editor
    gnome-tweaks
    extension-manager
    gnome-shell-extension-appindicator  # AppIndicator / KStatusNotifierItem (extra)
    mission-center
    loupe
    ptyxis
    malcontent                          # App permission controls in Settings -> Applications

    # Gaming (without cachyos-gaming-applications to stay minimal)
    cachyos-gaming-meta
    gamescope
    goverlay
    heroic-games-launcher-bin
    lib32-mangohud
    steam
    gamemode
    lib32-gamemode

    # Multimedia & design
    ffmpeg
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-plugins-ugly
    gst-libav
    celluloid
    krita
    qbittorrent

    # Development / Containers / AI
    docker
    docker-compose
    docker-buildx
    python-pip
    jdk-openjdk
    uv
    zed
    opencode-desktop

    # Browsers & office (cachyos & extra repos)
    firefox
    brave-bin
    euro-office-bin
)

# Official upstream-maintained AUR packages
AUR_OFFICIAL_PACKAGES=(
    dopamine-official   # Maintained by digimezzo (Dopamine author)
    zapfast-bin         # Maintained by crmne (ZapFast author)
)

# Community-maintained AUR packages (no pacman, Flatpak, or AppImage alternative)
AUR_COMMUNITY_PACKAGES=(
    gnome-shell-extension-gsconnect  # GSConnect (GNOME 46-51)
    ttf-comfortaa                    # Comfortaa font
    ttf-ms-fonts                     # Arial, Arial Black, Comic Sans MS, Georgia, Impact, Times New Roman, Trebuchet, Verdana
    ttf-vista-fonts                  # Calibri (fetched from PowerPoint Viewer archive)
)

# GNOME Shell extension UUIDs to enable automatically
GNOME_EXTENSIONS_ENABLE=(
    "appindicatorsupport@rgcjonas.gmail.com"
    "gsconnect@andyholmes.github.io"
)

# Flatpak applications (Flathub)
FLATPAK_PACKAGES=(
    com.vysp3r.ProtonPlus
    it.mijorus.gearlever
    org.gnome.gitlab.somas.Apostrophe
)

# Non-vital bloatware packages removed unattended (pacman -Rns).
# Order matters to release reverse dependencies cleanly (e.g., sushi -> papers).
# KEPT: flatpak (--asexplicit), malcontent, gst-plugins-base, gnome-text-editor,
# orca, nano, vim, Btrfs tooling, hwloc (ROCm), cups-pk-helper (gnome-control-center),
# libcups, and avahi.
BLOAT_PACKAGES=(
    # CachyOS GUI / redundant / other shell configs / micro
    cachyos-hello
    cachyos-kernel-manager
    cachyos-packageinstaller
    cachy-update
    shelly
    octopi
    cachyos-wallpapers
    cachyos-benchmarker
    cachyos-alacritty-config
    cachyos-fish-config
    cachyos-zsh-config
    cachyos-micro-settings
    micro

    # Alternative terminals (replaced by ptyxis)
    alacritty
    kitty
    gnome-console
    gnome-terminal

    # Redundant system monitors (replaced by mission-center)
    resources
    gnome-system-monitor

    # Nautilus quick-previewer & PDF readers (sushi must precede papers)
    sushi
    papers
    evince

    # Printing stack (leaves to daemon; excludes cups-pk-helper)
    cups-pdf
    system-config-printer
    hplip
    gutenprint
    cups-filters
    cups

    # Chosen GNOME / system utilities to remove
    meld
    gnome-power-manager
    decibels
    baobab
    file-roller
    gnome-disk-utility
    gnome-clocks
    gnome-characters
    gnome-font-viewer
    gnome-logs
    gnome-user-docs
    rygel
    gnome-remote-desktop
    gnome-user-share

    # Other non-essential / replaced GNOME & media apps
    gnome-software
    gedit
    epiphany
    totem
    showtime
    eog
    gnome-music
    gnome-tour
    gnome-maps
    gnome-weather
    gnome-contacts
    gnome-calendar
    gnome-connections
    simple-scan
    cheese
    snapshot
    yelp
    gnome-nettool
    gnome-screenshot
    vlc-plugins-all
    vlc
)

# Noisy .desktop launchers from required packages to hide (NoDisplay=true)
# via persistent overrides in ~/.local/share/applications/.
HIDDEN_DESKTOP_FILES=(
    cmake-gui.desktop               # cmake -> rocm-cmake -> rocm-hip-sdk
    lstopo.desktop                  # hwloc -> openmpi -> rocalution -> rocm-hip-sdk
    jconsole-java-openjdk.desktop   # jdk-openjdk
    jshell-java-openjdk.desktop     # jdk-openjdk
    qv4l2.desktop                   # v4l-utils -> ffmpeg / gst-plugins-good
    qvidcap.desktop                 # v4l-utils -> ffmpeg / gst-plugins-good
    vkcube.desktop                  # vulkan-tools -> zed / goverlay
    vkcubepp.desktop                # vulkan-tools -> zed / goverlay
)

# ---------------------------
# GLOBAL STATE & LOGGING
# ---------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

CURRENT_STEP="Initialization"
ERROR_COUNT=0
WARN_COUNT=0
LOG_DIR="$HOME/Documents/Logs"
ERROR_LOG="$LOG_DIR/post_install_errors_$(date +%Y%m%d_%H%M%S).log"
LOG_INITIALIZED=false
SUDO_KEEPALIVE_PID=""
REPO_DIR=""
TMP_REPO_DIR=""
CLONED_TEMP_REPO=false
DISPLAY_HOST_IP="<YOUR_IP>"
SELECTED_GPU_STACK="none"
DETECTED_AMD_GFX=""
APPLIED_HSA_OVERRIDE="none"
SCRIPT_START="$(date '+%Y-%m-%d %H:%M:%S')"

info() { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
ok()   { printf "${GREEN}[ OK ]${NC} %s\n" "$*"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$*"; }
err()  { printf "${RED}[ERR ]${NC} %s\n" "$*" >&2; }

section() {
    CURRENT_STEP="$*"
    printf "\n${BLUE}============================================================${NC}\n"
    printf "${BLUE}  %s${NC}\n" "$*"
    printf "${BLUE}============================================================${NC}\n"
}

init_error_log() {
    if mkdir -p "$LOG_DIR" 2>/dev/null; then
        cat <<EOF > "$ERROR_LOG"
================================================================================
  ERROR & WARNING LOG - CACHYOS POST-INSTALL
  Started:      $SCRIPT_START
  User:         $USER
  Host:         $(hostname 2>/dev/null || echo "unknown")
  Repo:         $REPO_URL
  Local config: $LOCAL_CFG_DIR
================================================================================

EOF
        LOG_INITIALIZED=true
    else
        warn "Could not create $LOG_DIR for the error log."
    fi
}

log_issue() {
    local severity="$1"
    local action="$2"
    local rc="$3"
    local explanation="$4"
    local fix_hint="$5"
    local detail="${6:-}"

    if [[ "$severity" == "WARN" ]]; then
        ((WARN_COUNT++))
        warn "$explanation"
    else
        ((ERROR_COUNT++))
        err "$explanation"
    fi

    if [[ "$LOG_INITIALIZED" == true ]]; then
        {
            printf "--------------------------------------------------------------------------------\n"
            printf "[%s] [%s] Step: %s\n" "$(date '+%Y-%m-%d %H:%M:%S')" "$severity" "$CURRENT_STEP"
            printf "Action / Command: %s\n" "$action"
            printf "Exit code:        %s\n" "$rc"
            printf "What happened:    %s\n" "$explanation"
            printf "How to fix:       %s\n" "$fix_hint"
            if [[ -n "$detail" ]]; then
                printf "Captured stderr (last lines):\n"
                printf "%s\n" "$detail" | sed 's/^/    /'
            fi
            printf "\n"
        } >> "$ERROR_LOG"
    fi
}

run_logged() {
    local severity="$1"
    local explanation="$2"
    local fix_hint="$3"
    shift 3

    local err_tmp rc detail=""
    err_tmp="$(mktemp)"
    "$@" 2>"$err_tmp"
    rc=$?

    if [[ -s "$err_tmp" ]]; then
        cat "$err_tmp" >&2
    fi

    if [[ "$rc" -ne 0 ]]; then
        [[ -s "$err_tmp" ]] && detail="$(tail -n 30 "$err_tmp")"
        log_issue "$severity" "$*" "$rc" "$explanation" "$fix_hint" "$detail"
    fi

    rm -f "$err_tmp"
    return "$rc"
}

write_log_summary() {
    local final_rc="$1"
    if [[ "$LOG_INITIALIZED" == true ]]; then
        {
            printf "================================================================================\n"
            printf "  LOG SUMMARY\n"
            printf "  Finished:       %s\n" "$(date '+%Y-%m-%d %H:%M:%S')"
            printf "  Final code:     %s\n" "$final_rc"
            printf "  GPU stack:      %s (AMD gfx: %s | HSA override: %s)\n" \
                "$SELECTED_GPU_STACK" "${DETECTED_AMD_GFX:-n/a}" "$APPLIED_HSA_OVERRIDE"
            printf "  Total errors:   %s\n" "$ERROR_COUNT"
            printf "  Total warnings: %s\n" "$WARN_COUNT"
            if [[ "$ERROR_COUNT" -eq 0 && "$WARN_COUNT" -eq 0 && "$final_rc" -eq 0 ]]; then
                printf "  Status:         Completed with zero errors and zero warnings.\n"
            elif [[ "$final_rc" -ne 0 ]]; then
                printf "  Status:         Script exited early before completion (see entries above).\n"
            else
                printf "  Status:         Finished with issues (see entries above).\n"
            fi
            printf "================================================================================\n"
        } >> "$ERROR_LOG"
    fi
}

cleanup_and_finish() {
    local final_rc=$?
    [[ -n "$SUDO_KEEPALIVE_PID" ]] && kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    if [[ "$CLONED_TEMP_REPO" == true && -n "$TMP_REPO_DIR" && -d "$TMP_REPO_DIR" ]]; then
        rm -rf "$TMP_REPO_DIR" 2>/dev/null || true
    fi
    write_log_summary "$final_rc"
    if [[ "$LOG_INITIALIZED" == true ]]; then
        printf "\n${BLUE}[LOG ]${NC} Report saved to: %s (errors: %s, warnings: %s)\n" \
            "$ERROR_LOG" "$ERROR_COUNT" "$WARN_COUNT"
    fi
}
trap cleanup_and_finish EXIT

ensure_repo() {
    if [[ -n "$REPO_DIR" && -d "$REPO_DIR/config" && -d "$REPO_DIR/scripts" ]]; then
        return 0
    fi

    if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
        local candidate_root
        candidate_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
        if [[ -d "$candidate_root/config" && -d "$candidate_root/scripts" ]]; then
            REPO_DIR="$candidate_root"
            ok "Using local repository checkout: $REPO_DIR"
            return 0
        fi
    fi

    if ! command -v git >/dev/null 2>&1; then
        log_issue "ERROR" "command -v git" "1" \
            "git is not available, so $REPO_URL could not be cloned." \
            "Install git with 'sudo pacman -S git' and re-run the script."
        return 1
    fi

    TMP_REPO_DIR="$(mktemp -d)"
    CLONED_TEMP_REPO=true
    info "Cloning $REPO_URL ..."
    if run_logged "ERROR" \
        "Failed to clone $REPO_URL." \
        "Check your internet connection and verify the repo URL is public and reachable." \
        git clone --depth 1 "$REPO_URL" "$TMP_REPO_DIR"; then
        REPO_DIR="$TMP_REPO_DIR"
        ok "Repository cloned temporarily to $REPO_DIR."
        return 0
    fi

    REPO_DIR=""
    return 1
}

# Safely parse allowed keys from a simple KEY=VALUE file (no source/eval)
load_kv_file() {
    local file="$1"
    shift
    [[ -f "$file" ]] || return 1

    local allowed=" $* "
    local raw_line key val
    while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
        raw_line="${raw_line%$'\r'}"
        [[ "$raw_line" =~ ^[[:space:]]*(#|$) ]] && continue
        [[ "$raw_line" == *"="* ]] || continue
        key="$(printf "%s" "${raw_line%%=*}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        val="$(printf "%s" "${raw_line#*=}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        if [[ "$val" =~ ^\"([^\"]*)\" ]]; then
            val="${BASH_REMATCH[1]}"
        elif [[ "$val" =~ ^\'([^\']*)\' ]]; then
            val="${BASH_REMATCH[1]}"
        else
            val="${val%%#*}"
            val="$(printf "%s" "$val" | sed 's/[[:space:]]*$//')"
        fi
        [[ "$allowed" == *" $key "* ]] || continue
        case "$key" in
            STATIC_IP)                STATIC_IP="$val" ;;
            STATIC_PREFIX)            STATIC_PREFIX="$val" ;;
            STATIC_GATEWAY)           STATIC_GATEWAY="$val" ;;
            LAN_SUBNET)               LAN_SUBNET="$val" ;;
            GPU_COMPUTE_STACK)        GPU_COMPUTE_STACK="$val" ;;
            HSA_OVERRIDE_GFX_VERSION) HSA_OVERRIDE_CFG="$val" ;;
        esac
    done < "$file"
    return 0
}

compute_cidr_from_ip() {
    python3 - "$1" "$2" <<'PYEOF' 2>/dev/null
import ipaddress, sys
print(str(ipaddress.ip_network(f"{sys.argv[1]}/{sys.argv[2]}", strict=False)))
PYEOF
}

detect_active_ipv4_info() {
    python3 - <<'PYEOF' 2>/dev/null
import ipaddress, subprocess
try:
    route = subprocess.check_output(["ip", "-4", "route", "show", "default"], text=True).strip()
    dev = ""
    for line in route.splitlines():
        parts = line.split()
        if "dev" in parts:
            dev = parts[parts.index("dev") + 1]
            break
    if not dev:
        raise SystemExit(1)
    addr_out = subprocess.check_output(["ip", "-4", "addr", "show", "dev", dev], text=True)
    for line in addr_out.splitlines():
        line = line.strip()
        if line.startswith("inet "):
            iface = ipaddress.ip_interface(line.split()[1])
            print(f"{iface.ip}|{iface.network}")
            raise SystemExit(0)
except Exception:
    pass
raise SystemExit(1)
PYEOF
}

# Set or remove a key in /etc/environment cleanly (only writes & backs up when changed)
update_etc_environment() {
    local target_key="$1"
    local target_val="$2"   # Empty string = remove key
    local env_file="/etc/environment"
    local err_tmp rc result

    err_tmp="$(mktemp)"
    result="$(sudo python3 - "$env_file" "$target_key" "$target_val" <<'PYEOF' 2>"$err_tmp"
import datetime, os, re, shutil, sys

path, key, val = sys.argv[1], sys.argv[2], sys.argv[3]
exists = os.path.exists(path)
orig_lines = []
if exists:
    with open(path, "r", encoding="utf-8") as f:
        orig_lines = f.read().splitlines()

new_lines = []
found = False
for line in orig_lines:
    if re.match(rf"^\s*{re.escape(key)}\s*=", line):
        if val and not found:
            new_lines.append(f"{key}={val}")
            found = True
        # Skip duplicates or remove when val == ""
    else:
        new_lines.append(line)

if val and not found:
    new_lines.append(f"{key}={val}")

if new_lines == orig_lines:
    print("UNCHANGED")
    raise SystemExit(0)

if exists:
    ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    shutil.copy2(path, f"{path}.bak.{ts}")

with open(path, "w", encoding="utf-8") as f:
    if new_lines:
        f.write("\n".join(new_lines) + "\n")
    else:
        f.write("")

print("UPDATED" if val else "REMOVED")
PYEOF
)"
    rc=$?
    if [[ "$rc" -ne 0 ]]; then
        [[ -s "$err_tmp" ]] && cat "$err_tmp" >&2
        log_issue "ERROR" "update_etc_environment $target_key" "$rc" \
            "Failed to update '$target_key' in $env_file." \
            "Edit $env_file manually with sudo nano $env_file." \
            "$(tail -n 20 "$err_tmp" 2>/dev/null)"
        rm -f "$err_tmp"
        return 1
    fi
    rm -f "$err_tmp"

    case "$result" in
        UPDATED)   ok "Set $target_key=$target_val in $env_file (takes full effect after reboot)." ;;
        REMOVED)   ok "Removed obsolete $target_key from $env_file (takes full effect after reboot)." ;;
        UNCHANGED)
            if [[ -n "$target_val" ]]; then
                ok "$target_key=$target_val is already set in $env_file."
            else
                ok "$target_key is not present in $env_file (nothing to remove)."
            fi
            ;;
    esac
    return 0
}

# Detect PCI display vendors and best AMD KFD gfx target (prefers discrete GPU with largest VRAM)
detect_gpu_info() {
    python3 - <<'PYEOF'
import glob, os

vendors = set()
for dev_dir in glob.glob("/sys/bus/pci/devices/*"):
    cls_file = os.path.join(dev_dir, "class")
    ven_file = os.path.join(dev_dir, "vendor")
    if not (os.path.isfile(cls_file) and os.path.isfile(ven_file)):
        continue
    try:
        cls = open(cls_file, encoding="utf-8").read().strip().lower()
        ven = open(ven_file, encoding="utf-8").read().strip().lower()
    except OSError:
        continue
    if cls.startswith("0x03"):
        vendors.add(ven)

has_nvidia = "1" if "0x10de" in vendors else "0"
has_amd    = "1" if "0x1002" in vendors else "0"
has_intel  = "1" if "0x8086" in vendors else "0"

# Collect AMD KFD GPU nodes and prefer largest dedicated VRAM (then simd_count)
candidates = []
for prop_file in sorted(glob.glob("/sys/class/kfd/kfd/topology/nodes/*/properties")):
    props = {}
    try:
        with open(prop_file, encoding="utf-8") as f:
            for line in f:
                parts = line.split()
                if len(parts) == 2:
                    props[parts[0]] = parts[1]
    except OSError:
        continue
    ver = int(props.get("gfx_target_version", "0") or "0")
    if ver <= 0:
        continue
    simd = int(props.get("simd_count", "0") or "0")
    vram = int(props.get("local_mem_size", "0") or "0")
    render_minor = props.get("drm_render_minor", "")
    if render_minor:
        vram_path = f"/sys/class/drm/renderD{render_minor}/device/mem_info_vram_total"
        if os.path.isfile(vram_path):
            try:
                vram = max(vram, int(open(vram_path, encoding="utf-8").read().strip()))
            except (OSError, ValueError):
                pass
    major = ver // 10000
    minor = (ver // 100) % 100
    step = ver % 100
    gfx = f"gfx{major}{minor}{step:x}"
    candidates.append((vram, simd, gfx))

best_gfx = ""
if candidates:
    candidates.sort(reverse=True)
    best_gfx = candidates[0][2]

print(f"{has_nvidia}|{has_amd}|{has_intel}|{best_gfx}")
PYEOF
}

# ---------------------------
# PRE-FLIGHT CHECKS
# ---------------------------
if [[ "$EUID" -eq 0 ]]; then
    err "DO NOT run this script as root or with sudo."
    err "Run it as your regular user: ./$(basename "$0")"
    exit 1
fi

init_error_log

USER_NAME="$USER"
info "Local machine config directory: $LOCAL_CFG_DIR"

info "Requesting sudo privileges for system tasks..."
if ! sudo -v; then
    log_issue "ERROR" "sudo -v" "$?" \
        "Could not acquire sudo privileges (wrong password, cancelled, or missing sudoers permission)." \
        "Re-run the script and enter your password correctly; check with: groups"
    exit 1
fi

while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done &
SUDO_KEEPALIVE_PID=$!

# ---------------------------
# 1. SET BASH AS DEFAULT LOGIN SHELL
# ---------------------------
section "1. Set bash as permanent default login shell"
BASH_PATH="/usr/bin/bash"
[[ -x "$BASH_PATH" ]] || BASH_PATH="$(command -v bash)"

if ! grep -qx "$BASH_PATH" /etc/shells; then
    if run_logged "ERROR" \
        "Could not add $BASH_PATH to /etc/shells." \
        "Check file permissions or add it manually: echo '$BASH_PATH' | sudo tee -a /etc/shells" \
        bash -c "echo '$BASH_PATH' | sudo tee -a /etc/shells >/dev/null"; then
        ok "Added $BASH_PATH to /etc/shells."
    fi
fi

CURRENT_LOGIN_SHELL="$(getent passwd "$USER_NAME" | cut -d: -f7)"
if [[ "$CURRENT_LOGIN_SHELL" != "$BASH_PATH" && "$CURRENT_LOGIN_SHELL" != "/bin/bash" ]]; then
    if run_logged "ERROR" \
        "chsh failed to change the login shell of '$USER_NAME' to '$BASH_PATH'." \
        "Ensure '$BASH_PATH' is listed in /etc/shells and run: sudo chsh -s $BASH_PATH $USER_NAME" \
        sudo chsh -s "$BASH_PATH" "$USER_NAME"; then
        ok "Login shell changed to $BASH_PATH (full effect after reboot)."
    fi
else
    ok "Login shell is already bash ($CURRENT_LOGIN_SHELL)."
fi

# ---------------------------
# 2. UPDATE SYSTEM
# ---------------------------
section "2. Update system (pacman -Syu)"
sudo pacman -Syu
RC=$?
if [[ "$RC" -eq 0 ]]; then
    ok "System updated."
else
    log_issue "ERROR" "sudo pacman -Syu" "$RC" \
        "Full system upgrade failed; aborting to avoid a partial upgrade." \
        "Common causes: offline network, stale /var/lib/pacman/db.lck, unreachable mirrors, or package conflict. Try 'sudo cachyos-rate-mirrors && sudo pacman -Syu'."
    exit 1
fi

# ---------------------------
# 3. INSTALL & VERIFY PARU
# ---------------------------
section "3. Install and verify paru"
sudo pacman -S --needed base-devel git
RC=$?
if [[ "$RC" -ne 0 ]]; then
    log_issue "ERROR" "sudo pacman -S --needed base-devel git" "$RC" \
        "Failed to install 'base-devel' and 'git' required to build AUR packages." \
        "Run 'sudo pacman -S --needed base-devel git' manually to inspect the exact error."
    exit 1
fi

if ! command -v paru >/dev/null 2>&1; then
    info "Installing paru from CachyOS repository..."
    sudo pacman -S --needed paru
    RC=$?
    if [[ "$RC" -ne 0 ]]; then
        log_issue "WARN" "sudo pacman -S --needed paru" "$RC" \
            "Could not install paru from pacman; falling back to building from AUR." \
            "Ignore this warning if the AUR fallback succeeds."
        PARU_BUILD_DIR="$(mktemp -d)"
        if run_logged "ERROR" \
            "Could not clone paru from aur.archlinux.org." \
            "Verify network connectivity to AUR and retry: git clone https://aur.archlinux.org/paru.git" \
            git clone https://aur.archlinux.org/paru.git "$PARU_BUILD_DIR/paru"; then
            if ! (cd "$PARU_BUILD_DIR/paru" && makepkg -si); then
                log_issue "ERROR" "makepkg -si (paru)" "$?" \
                    "Failed to build/install paru from AUR." \
                    "Check rust/cargo dependencies and run 'makepkg -si' inside a clone of https://aur.archlinux.org/paru.git."
            fi
        fi
        rm -rf "$PARU_BUILD_DIR"
    fi
fi

if command -v paru >/dev/null 2>&1 && paru --version >/dev/null 2>&1; then
    ok "paru is ready: $(paru --version | head -n 1)"
else
    log_issue "ERROR" "paru --version" "1" \
        "paru is missing or failed to run (possible libalpm mismatch after pacman upgrade)." \
        "Rebuild paru from AUR or install it with 'sudo pacman -S paru'."
    exit 1
fi

# ---------------------------
# 4. CONFIGURE /etc/fstab FROM ~/.config/cachyos-local/fstab.local
# ---------------------------
section "4. Configure /etc/fstab and mount extra disks"
if [[ -f "$FSTAB_LOCAL_FILE" ]]; then
    NEW_ENTRIES_TMP="$(mktemp)"
    MOUNTPOINTS_TMP="$(mktemp)"
    MERGED_FSTAB_TMP="$(mktemp)"
    PARSE_ERR_TMP="$(mktemp)"

    python3 - "$FSTAB_LOCAL_FILE" /etc/fstab "$NEW_ENTRIES_TMP" "$MOUNTPOINTS_TMP" <<'PYEOF' 2>"$PARSE_ERR_TMP"
import sys

local_path, etc_fstab_path, new_out_path, mp_out_path = sys.argv[1:5]

def parse_fstab_lines(path):
    entries = []
    with open(path, "r", encoding="utf-8") as f:
        for lineno, raw in enumerate(f.read().splitlines(), start=1):
            stripped = raw.replace("\r", "").strip()
            if not stripped or stripped.startswith("#"):
                continue
            fields = stripped.split()
            entries.append((lineno, stripped, fields))
    return entries

existing_pairs = set()
existing_mps = set()
for _, _, fields in parse_fstab_lines(etc_fstab_path):
    if len(fields) >= 2:
        existing_pairs.add((fields[0], fields[1]))
        if fields[1] not in ("none", "swap"):
            existing_mps.add(fields[1])

new_lines = []
mountpoints = []
errors = []

for lineno, line, fields in parse_fstab_lines(local_path):
    if len(fields) < 4 or len(fields) > 6:
        errors.append(f"Line {lineno}: expected 4 to 6 fields (got {len(fields)}): {line}")
        continue
    spec, mp, fstype, opts = fields[0], fields[1], fields[2], fields[3]
    if mp != "none" and not mp.startswith("/"):
        errors.append(f"Line {lineno}: mountpoint must start with '/' or be 'none': {mp}")
        continue
    if (spec, mp) in existing_pairs or (mp not in ("none", "swap") and mp in existing_mps):
        print(f"SKIP_DUP|{spec} -> {mp}")
        continue
    if mp not in ("none", "swap") and "nofail" not in opts.split(",") and mp not in ("/", "/boot", "/boot/efi"):
        print(f"WARN_NOFAIL|{spec} -> {mp}")
    new_lines.append(line)
    if mp not in ("none", "swap"):
        mountpoints.append(mp)
    existing_pairs.add((spec, mp))
    if mp not in ("none", "swap"):
        existing_mps.add(mp)

if errors:
    for e in errors:
        print(e, file=sys.stderr)
    raise SystemExit(2)

with open(new_out_path, "w", encoding="utf-8") as f:
    for nl in new_lines:
        f.write(nl + "\n")

with open(mp_out_path, "w", encoding="utf-8") as f:
    for mp in mountpoints:
        f.write(mp + "\n")
PYEOF
    PARSE_OUT_RC=$?

    if [[ "$PARSE_OUT_RC" -ne 0 ]]; then
        [[ -s "$PARSE_ERR_TMP" ]] && cat "$PARSE_ERR_TMP" >&2
        log_issue "ERROR" "Parse $FSTAB_LOCAL_FILE" "$PARSE_OUT_RC" \
            "Invalid fstab syntax detected in '$FSTAB_LOCAL_FILE'; /etc/fstab was NOT modified." \
            "Fix the lines listed above (see examples/fstab.local.example) and re-run." \
            "$(tail -n 30 "$PARSE_ERR_TMP" 2>/dev/null)"
    else
        DECODED_MPS=()
        while IFS= read -r raw_mp || [[ -n "$raw_mp" ]]; do
            [[ -z "$raw_mp" ]] && continue
            decoded_mp="${raw_mp//\\040/ }"
            DECODED_MPS+=("$decoded_mp")
            run_logged "ERROR" \
                "Could not create mountpoint directory '$decoded_mp'." \
                "Check parent permissions or run: sudo mkdir -p '$decoded_mp'" \
                sudo mkdir -p "$decoded_mp" || true
        done < "$MOUNTPOINTS_TMP"

        if [[ -s "$NEW_ENTRIES_TMP" ]]; then
            cp /etc/fstab "$MERGED_FSTAB_TMP"
            printf "\n# Local disks from %s\n" "$FSTAB_LOCAL_FILE" >> "$MERGED_FSTAB_TMP"
            cat "$NEW_ENTRIES_TMP" >> "$MERGED_FSTAB_TMP"

            VERIFY_OUT_TMP="$(mktemp)"
            sudo findmnt --verify --tab-file "$MERGED_FSTAB_TMP" >"$VERIFY_OUT_TMP" 2>&1
            VERIFY_RC=$?
            if [[ "$VERIFY_RC" -ne 0 ]]; then
                cat "$VERIFY_OUT_TMP" >&2
                log_issue "ERROR" "sudo findmnt --verify --tab-file" "$VERIFY_RC" \
                    "Validation of merged /etc/fstab failed; /etc/fstab was NOT modified (boot safety guard)." \
                    "Check UUIDs with 'lsblk -f' and review the lines in '$FSTAB_LOCAL_FILE'." \
                    "$(tail -n 30 "$VERIFY_OUT_TMP" 2>/dev/null)"
            else
                [[ -s "$VERIFY_OUT_TMP" ]] && cat "$VERIFY_OUT_TMP"
                sudo cp /etc/fstab "/etc/fstab.bak.$(date +%Y%m%d_%H%M%S)"
                if run_logged "ERROR" \
                    "Failed to append validated entries to /etc/fstab." \
                    "Check /etc/fstab.bak.* and sudo write permissions." \
                    bash -c "printf '\n# Local disks from %s\n' '$FSTAB_LOCAL_FILE' | sudo tee -a /etc/fstab >/dev/null && sudo tee -a /etc/fstab < '$NEW_ENTRIES_TMP' >/dev/null"; then
                    ok "Validated entries appended to /etc/fstab."
                fi
            fi
            rm -f "$VERIFY_OUT_TMP"

            run_logged "WARN" \
                "systemctl daemon-reload returned an error after editing /etc/fstab." \
                "Validate syntax with: sudo findmnt --verify --verbose" \
                sudo systemctl daemon-reload

            run_logged "WARN" \
                "mount -a failed to mount one or more entries (possible dirty NTFS volume or disconnected drive)." \
                "Inspect with 'sudo journalctl -xe' and 'lsblk -f'. If dual-booting Windows, disable Fast Startup and shut down Windows fully." \
                sudo mount -a

            for mp in "${DECODED_MPS[@]}"; do
                if mountpoint -q "$mp"; then
                    mp_opts="$(findmnt -no OPTIONS "$mp")"
                    ok "Mounted: $mp ($mp_opts)"
                else
                    log_issue "ERROR" "mountpoint -q $mp" "1" \
                        "Expected mountpoint '$mp' is NOT mounted after mount -a." \
                        "Check with 'lsblk -f' and 'sudo mount -v \"$mp\"'."
                fi
            done
        else
            ok "No new entries to add from $FSTAB_LOCAL_FILE (already present in /etc/fstab)."
        fi
    fi

    rm -f "$NEW_ENTRIES_TMP" "$MOUNTPOINTS_TMP" "$MERGED_FSTAB_TMP" "$PARSE_ERR_TMP"
else
    info "No $FSTAB_LOCAL_FILE found; skipping extra /etc/fstab entries."
fi

# ---------------------------
# 5. INSTALL & VERIFY FLATPAK
# ---------------------------
section "5. Install and verify Flatpak + Flathub"
sudo pacman -S --needed flatpak
RC=$?
if [[ "$RC" -ne 0 ]]; then
    log_issue "ERROR" "sudo pacman -S --needed flatpak" "$RC" \
        "Failed to install Flatpak." \
        "Run 'sudo pacman -S --needed flatpak' manually to see the exact error."
fi

# CRITICAL: If flatpak was preinstalled as a dependency of 'malcontent',
# --needed keeps it as --asdeps unless explicitly marked here.
if pacman -Qq flatpak >/dev/null 2>&1; then
    run_logged "ERROR" \
        "Could not mark 'flatpak' as explicitly installed (--asexplicit)." \
        "Run manually: sudo pacman -D --asexplicit flatpak" \
        sudo pacman -D --asexplicit flatpak
fi

if command -v flatpak >/dev/null 2>&1; then
    run_logged "ERROR" \
        "Failed to add Flathub remote to Flatpak." \
        "Check connectivity to dl.flathub.org and run: flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo" \
        flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

    if flatpak remotes --columns=name | grep -qx "flathub"; then
        ok "Flatpak ready ($(flatpak --version)) with Flathub enabled and protected (--asexplicit)."
    else
        log_issue "ERROR" "flatpak remotes" "1" \
            "Flatpak is installed, but the 'flathub' remote is missing." \
            "Check 'flatpak remotes' and re-add Flathub."
    fi
else
    log_issue "ERROR" "command -v flatpak" "1" \
        "Flatpak is unavailable; ProtonPlus, Gear Lever, and Apostrophe will be skipped." \
        "Install 'flatpak' with pacman and install the Flatpak apps manually."
fi

# ---------------------------
# 6. INSTALL PACMAN PACKAGES
# ---------------------------
section "6. Install packages from pacman"
sudo pacman -S --needed "${PACMAN_PACKAGES[@]}"
RC=$?
if [[ "$RC" -eq 0 ]]; then
    ok "pacman packages installed."
else
    log_issue "ERROR" "sudo pacman -S --needed <PACMAN_PACKAGES>" "$RC" \
        "One or more pacman packages failed to install (renamed package, conflict, low disk space, network error, or cancelled)." \
        "Check free disk space with 'df -h /', refresh mirrors if needed, and re-run the install command."
fi

# Mark all requested packages (and flatpak) explicit so 'pacman -Rns' cleanup never removes them.
INSTALLED_EXPLICIT=()
for pkg in flatpak "${PACMAN_PACKAGES[@]}"; do
    pacman -Qq "$pkg" >/dev/null 2>&1 && INSTALLED_EXPLICIT+=("$pkg")
done
if [[ "${#INSTALLED_EXPLICIT[@]}" -gt 0 ]]; then
    if run_logged "WARN" \
        "Could not mark some requested packages as --asexplicit." \
        "Run manually: sudo pacman -D --asexplicit flatpak malcontent gst-plugins-base ffmpeg gnome-shell-extension-appindicator" \
        sudo pacman -D --asexplicit "${INSTALLED_EXPLICIT[@]}"; then
        ok "All requested packages protected as --asexplicit."
    fi
fi

# ---------------------------
# 7. AUTO-DETECT GPU & CONFIGURE COMPUTE STACK (ROCm / CUDA / HSA OVERRIDE)
# ---------------------------
section "7. Detect GPU and configure compute stack (ROCm / CUDA)"
load_kv_file "$GPU_ENV_FILE" GPU_COMPUTE_STACK HSA_OVERRIDE_GFX_VERSION || true
GPU_COMPUTE_STACK="${GPU_COMPUTE_STACK,,}"
HSA_OVERRIDE_CFG="${HSA_OVERRIDE_CFG,,}"

GPU_INFO="$(detect_gpu_info)"
IFS='|' read -r HAS_NVIDIA HAS_AMD HAS_INTEL DETECTED_AMD_GFX <<< "$GPU_INFO"
info "Detected PCI display vendors -> NVIDIA=$HAS_NVIDIA | AMD=$HAS_AMD (best KFD target: ${DETECTED_AMD_GFX:-none}) | Intel=$HAS_INTEL"

case "$GPU_COMPUTE_STACK" in
    auto|"")
        if [[ "$HAS_NVIDIA" == "1" ]]; then
            SELECTED_GPU_STACK="cuda"
        elif [[ "$HAS_AMD" == "1" ]]; then
            SELECTED_GPU_STACK="rocm"
        else
            SELECTED_GPU_STACK="none"
        fi
        ;;
    rocm|cuda|none)
        SELECTED_GPU_STACK="$GPU_COMPUTE_STACK"
        info "GPU compute stack overridden by config/env: $SELECTED_GPU_STACK"
        ;;
    *)
        log_issue "WARN" "Validate GPU_COMPUTE_STACK" "1" \
            "Invalid GPU_COMPUTE_STACK='$GPU_COMPUTE_STACK'; falling back to auto-detection." \
            "Use one of: auto | rocm | cuda | none in $GPU_ENV_FILE."
        if [[ "$HAS_NVIDIA" == "1" ]]; then
            SELECTED_GPU_STACK="cuda"
        elif [[ "$HAS_AMD" == "1" ]]; then
            SELECTED_GPU_STACK="rocm"
        else
            SELECTED_GPU_STACK="none"
        fi
        ;;
esac

DESIRED_HSA_OVERRIDE=""

case "$SELECTED_GPU_STACK" in
    cuda)
        info "NVIDIA GPU selected -> installing CUDA toolkit (leaving kernel driver to CachyOS chwd)..."
        # Note: Arch 'cuda' automatically depends on 'opencl-nvidia'.
        # Install 'cudnn' manually if you run PyTorch/ONNX workloads: sudo pacman -S cudnn
        sudo pacman -S --needed cuda
        RC=$?
        if [[ "$RC" -eq 0 ]]; then
            sudo pacman -D --asexplicit cuda >/dev/null 2>&1 || true
            ok "CUDA toolkit installed (PATH is exported via /etc/profile.d/cuda.sh after reboot)."
        else
            log_issue "ERROR" "sudo pacman -S --needed cuda" "$RC" \
                "Failed to install the CUDA toolkit." \
                "Check free disk space ('cuda' is ~6 GB installed) and retry: sudo pacman -S --needed cuda"
        fi

        if ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi >/dev/null 2>&1; then
            log_issue "WARN" "nvidia-smi" "1" \
                "NVIDIA kernel driver does not appear active yet (nvidia-smi failed)." \
                "On CachyOS, install/repair drivers via chwd (e.g., check 'chwd --list-installed' and CachyOS Wiki)."
        else
            ok "NVIDIA driver active: $(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader | head -n 1)"
        fi

        # NVIDIA never needs HSA_OVERRIDE_GFX_VERSION; remove if left over from an AMD GPU
        update_etc_environment "HSA_OVERRIDE_GFX_VERSION" ""
        APPLIED_HSA_OVERRIDE="none"
        ;;

    rocm)
        info "AMD GPU selected -> installing ROCm HIP & OpenCL SDKs..."
        ROCM_PKGS=(rocm-hip-sdk rocm-opencl-sdk)
        sudo pacman -S --needed "${ROCM_PKGS[@]}"
        RC=$?
        if [[ "$RC" -eq 0 ]]; then
            sudo pacman -D --asexplicit "${ROCM_PKGS[@]}" >/dev/null 2>&1 || true
            ok "ROCm SDKs installed."
        else
            log_issue "ERROR" "sudo pacman -S --needed ${ROCM_PKGS[*]}" "$RC" \
                "Failed to install ROCm packages." \
                "Check free disk space ('df -h /') and retry: sudo pacman -S --needed rocm-hip-sdk rocm-opencl-sdk"
        fi

        if getent group render >/dev/null 2>&1 && getent group video >/dev/null 2>&1; then
            if run_logged "ERROR" \
                "Failed to add '$USER_NAME' to 'render' and 'video' groups required by ROCm." \
                "Run manually: sudo usermod -aG render,video $USER_NAME" \
                sudo usermod -aG render,video "$USER_NAME"; then
                ok "User '$USER_NAME' added to render and video groups (ROCm)."
            fi
        else
            log_issue "WARN" "getent group render/video" "1" \
                "'render' or 'video' group does not exist yet; ROCm may lack GPU access." \
                "Verify rocm-hip-sdk installation and check: getent group render video"
        fi

        # Fallback to rocminfo if KFD topology didn't yield a gfx target
        if [[ -z "$DETECTED_AMD_GFX" ]] && command -v rocminfo >/dev/null 2>&1; then
            DETECTED_AMD_GFX="$(rocminfo 2>/dev/null | awk '/^[[:space:]]*Name:[[:space:]]*gfx/ {print $2; exit}')"
        fi

        if [[ "$HSA_OVERRIDE_CFG" == "none" || "$HSA_OVERRIDE_CFG" == "unset" ]]; then
            DESIRED_HSA_OVERRIDE=""
            info "HSA_OVERRIDE_GFX_VERSION disabled explicitly via gpu.env/env."
        elif [[ "$HSA_OVERRIDE_CFG" != "auto" && -n "$HSA_OVERRIDE_CFG" ]]; then
            if [[ "$HSA_OVERRIDE_CFG" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                DESIRED_HSA_OVERRIDE="$HSA_OVERRIDE_CFG"
                info "HSA_OVERRIDE_GFX_VERSION forced via gpu.env/env: $DESIRED_HSA_OVERRIDE"
            else
                log_issue "WARN" "Validate HSA_OVERRIDE_GFX_VERSION" "1" \
                    "Invalid HSA_OVERRIDE_GFX_VERSION='$HSA_OVERRIDE_CFG' (expected X.Y.Z, auto, or none); ignoring." \
                    "Use format like 10.3.0 in $GPU_ENV_FILE."
            fi
        else
            case "$DETECTED_AMD_GFX" in
                # RDNA2 variants missing from AMD's official matrix / upstream MIOpen/PyTorch wheels
                gfx1031|gfx1032|gfx1033|gfx1034|gfx1035|gfx1036)
                    DESIRED_HSA_OVERRIDE="10.3.0"
                    info "Detected $DETECTED_AMD_GFX -> setting HSA_OVERRIDE_GFX_VERSION=10.3.0 for broad ROCm/MIOpen compatibility."
                    ;;
                # Officially supported targets in ROCm 10.2: no override (overrides can break these!)
                gfx1030|gfx1100|gfx1101|gfx1102|gfx1103|gfx1150|gfx1151|gfx1152|gfx1200|gfx1201|gfx908|gfx90a|gfx942|gfx950)
                    DESIRED_HSA_OVERRIDE=""
                    info "Detected natively supported target '$DETECTED_AMD_GFX' -> no HSA_OVERRIDE_GFX_VERSION needed."
                    ;;
                # Older architectures where HSA_OVERRIDE_GFX_VERSION is unreliable on modern ROCm
                gfx1010|gfx1011|gfx1012|gfx900|gfx902|gfx906|gfx90c|gfx803)
                    DESIRED_HSA_OVERRIDE=""
                    log_issue "WARN" "ROCm architecture check ($DETECTED_AMD_GFX)" "0" \
                        "AMD target '$DETECTED_AMD_GFX' is not reliably supported via HSA_OVERRIDE_GFX_VERSION on modern ROCm." \
                        "No override was set; prefer Vulkan backends (e.g., llama.cpp/Ollama Vulkan) for AI workloads."
                    ;;
                "")
                    DESIRED_HSA_OVERRIDE=""
                    log_issue "WARN" "AMD gfx target detection" "1" \
                        "Could not detect an AMD gfx target from KFD or rocminfo; not setting HSA_OVERRIDE_GFX_VERSION." \
                        "Check 'rocminfo | grep gfx' after reboot, or force a value in $GPU_ENV_FILE."
                    ;;
                *)
                    DESIRED_HSA_OVERRIDE=""
                    info "Unknown/new AMD target '$DETECTED_AMD_GFX' -> leaving HSA_OVERRIDE_GFX_VERSION unset to avoid breaking native support."
                    ;;
            esac
        fi

        update_etc_environment "HSA_OVERRIDE_GFX_VERSION" "$DESIRED_HSA_OVERRIDE"
        APPLIED_HSA_OVERRIDE="${DESIRED_HSA_OVERRIDE:-none}"
        ;;

    none)
        if [[ "$HAS_INTEL" == "1" ]]; then
            info "Intel GPU detected -> skipping ROCm and CUDA (install intel-compute-runtime if needed)."
        else
            info "No AMD/NVIDIA compute GPU selected -> skipping ROCm and CUDA."
        fi
        update_etc_environment "HSA_OVERRIDE_GFX_VERSION" ""
        APPLIED_HSA_OVERRIDE="none"
        ;;
esac

# ---------------------------
# 8. ENABLE DOCKER ON BOOT
# ---------------------------
section "8. Configure and enable Docker (start on boot)"
if command -v docker >/dev/null 2>&1; then
    if run_logged "ERROR" \
        "Failed to enable or start docker.service (possible active VPN bridge conflict or iptables/nftables issue)." \
        "Check 'sudo systemctl status docker.service && sudo journalctl -u docker -n 40'. If using a VPN, disconnect it, start Docker, then reconnect." \
        sudo systemctl enable --now docker.service; then
        ok "docker.service enabled on boot and running."
    fi

    # Comment out this block if you prefer running 'sudo docker' (docker group grants root-equivalent access).
    if getent group docker >/dev/null 2>&1; then
        if run_logged "ERROR" \
            "Failed to add '$USER_NAME' to the 'docker' group." \
            "Run manually: sudo usermod -aG docker $USER_NAME" \
            sudo usermod -aG docker "$USER_NAME"; then
            ok "User '$USER_NAME' added to docker group (active after reboot)."
        fi
    else
        log_issue "WARN" "getent group docker" "1" \
            "The 'docker' group does not exist yet in /etc/group." \
            "Verify Docker installation and run: sudo groupadd -f docker && sudo usermod -aG docker $USER_NAME"
    fi

    if run_logged "WARN" \
        "docker info failed while querying the newly started daemon." \
        "Check with: sudo systemctl status docker.service && sudo docker info" \
        bash -c "sudo docker info >/dev/null"; then
        ok "Docker ready: $(docker --version)"
    fi

    if run_logged "WARN" \
        "The 'docker compose' plugin did not respond properly." \
        "Verify with: pacman -Q docker-compose && docker compose version" \
        docker compose version; then
        ok "Docker Compose ready."
    fi
else
    log_issue "ERROR" "command -v docker" "1" \
        "Docker is not installed; skipping docker.service setup." \
        "Install it manually: sudo pacman -S --needed docker docker-compose docker-buildx"
fi

# ---------------------------
# 9. OFFICIAL UPSTREAM AUR PACKAGES
# ---------------------------
section "9. Install official upstream AUR packages (paru)"
paru -S --needed "${AUR_OFFICIAL_PACKAGES[@]}"
RC=$?
if [[ "$RC" -eq 0 ]]; then
    ok "Official AUR packages installed."
else
    log_issue "ERROR" "paru -S --needed ${AUR_OFFICIAL_PACKAGES[*]}" "$RC" \
        "Failed to install dopamine-official and/or zapfast-bin from AUR (cancelled review, checksum/source change, or build error)." \
        "Retry individually: paru -S dopamine-official  /  paru -S zapfast-bin"
fi

# ---------------------------
# 10. COMMUNITY AUR PACKAGES (GSCONNECT + FONTS)
# ---------------------------
section "10. Install community AUR packages (GSConnect & fonts)"
paru -S --needed "${AUR_COMMUNITY_PACKAGES[@]}"
RC=$?
if [[ "$RC" -eq 0 ]]; then
    ok "Community AUR packages installed."
else
    log_issue "ERROR" "paru -S --needed ${AUR_COMMUNITY_PACKAGES[*]}" "$RC" \
        "One or more community AUR packages failed (note: ttf-vista-fonts pulls from archive.org and may occasionally time out; gsconnect builds via meson/ninja/eslint/flake8/python-black)." \
        "Retry individually with: paru -S <package_name>"
fi

if command -v fc-cache >/dev/null 2>&1; then
    if run_logged "WARN" \
        "fc-cache returned an error while refreshing the font cache." \
        "Run manually: fc-cache -fv" \
        fc-cache -fv >/dev/null; then
        ok "Font cache refreshed (fc-cache -fv)."
    fi
fi

# ---------------------------
# 11. FLATPAK APPLICATIONS
# ---------------------------
section "11. Install Flatpak applications (Flathub)"
if command -v flatpak >/dev/null 2>&1; then
    for app_id in "${FLATPAK_PACKAGES[@]}"; do
        run_logged "ERROR" \
            "Failed to install '$app_id' from Flathub (network, disk space, or missing Flathub remote)." \
            "Retry manually: flatpak install flathub $app_id" \
            flatpak install -y flathub "$app_id"
    done
    ok "Flatpak installation step finished."
fi

# ---------------------------
# 12. KOHARU APPIMAGE VIA GEAR LEVER
# ---------------------------
section "12. Download Koharu (official AppImage) and integrate with Gear Lever"
APPIMAGE_DIR="$HOME/AppImages"
mkdir -p "$APPIMAGE_DIR"

ERR_TMP="$(mktemp)"
KOHARU_JSON="$(curl -fsSL https://api.github.com/repos/koharu-rs/koharu/releases/latest 2>"$ERR_TMP")"
RC=$?
if [[ "$RC" -ne 0 ]]; then
    [[ -s "$ERR_TMP" ]] && cat "$ERR_TMP" >&2
    log_issue "ERROR" "curl api.github.com/repos/koharu-rs/koharu/releases/latest" "$RC" \
        "Could not query GitHub API for the latest Koharu release (offline network or API rate limit)." \
        "Download the amd64.AppImage manually from https://github.com/koharu-rs/koharu/releases/latest and add it in Gear Lever." \
        "$(tail -n 20 "$ERR_TMP" 2>/dev/null)"
    KOHARU_URL=""
else
    KOHARU_URL="$(printf "%s" "$KOHARU_JSON" | python3 -c '
import json, sys
data = json.load(sys.stdin)
for asset in data.get("assets", []):
    name = asset.get("name", "")
    if name.endswith(".AppImage") and "amd64" in name and not name.endswith(".sig"):
        print(asset.get("browser_download_url", ""))
        break
' 2>/dev/null || true)"
fi
rm -f "$ERR_TMP"

if [[ -n "$KOHARU_URL" ]]; then
    KOHARU_FILE="$APPIMAGE_DIR/$(basename "$KOHARU_URL")"
    info "Downloading $KOHARU_URL ..."
    if run_logged "ERROR" \
        "Failed to download the Koharu AppImage from GitHub Releases." \
        "Download manually from '$KOHARU_URL' into $APPIMAGE_DIR." \
        curl -fL --progress-bar "$KOHARU_URL" -o "$KOHARU_FILE"; then
        chmod +x "$KOHARU_FILE"
        ok "Koharu saved to $KOHARU_FILE."
        if command -v flatpak >/dev/null 2>&1 && flatpak info it.mijorus.gearlever >/dev/null 2>&1; then
            if run_logged "WARN" \
                "Gear Lever CLI could not auto-integrate Koharu (Flatpak filesystem permissions or CLI flag change)." \
                "Open Gear Lever and drag in: $KOHARU_FILE" \
                flatpak run it.mijorus.gearlever --integrate "$KOHARU_FILE"; then
                ok "Koharu integrated with Gear Lever."
            fi
        fi
    fi
elif [[ "$RC" -eq 0 ]]; then
    log_issue "ERROR" "Find Koharu amd64.AppImage asset" "1" \
        "GitHub API responded, but no 'amd64' '.AppImage' asset was found (upstream filename may have changed)." \
        "Visit https://github.com/koharu-rs/koharu/releases/latest, grab the Linux x86_64 AppImage, and integrate it with Gear Lever."
fi

# ---------------------------
# 13. REMOVE NON-VITAL BLOATWARE
# ---------------------------
section "13. Remove non-vital packages"
for unit in cups.service cups.socket cups.path; do
    sudo systemctl disable --now "$unit" 2>/dev/null || true
done

REMOVED_COUNT=0
for pkg in "${BLOAT_PACKAGES[@]}"; do
    if pacman -Qq "$pkg" >/dev/null 2>&1; then
        info "Removing $pkg ..."
        if run_logged "WARN" \
            "Skipped removing '$pkg' because another installed package depends on it (-Rns protection)." \
            "Normal for shared dependencies. Inspect reverse dependencies with: pactree -r $pkg" \
            sudo pacman -Rns --noconfirm "$pkg"; then
            ok "Removed: $pkg"
            ((REMOVED_COUNT++))
        fi
    fi
done
ok "Cleanup complete ($REMOVED_COUNT packages removed)."

# Post-cleanup sanity check
for vital_bin in flatpak ffmpeg docker uv ptyxis tldr; do
    if ! command -v "$vital_bin" >/dev/null 2>&1; then
        log_issue "ERROR" "Post-cleanup check: $vital_bin" "1" \
            "ALERT: '$vital_bin' is missing after BLOAT_PACKAGES removal." \
            "Inspect /var/log/pacman.log and reinstall the corresponding package with pacman."
    fi
done

# ---------------------------
# 14. HIDE UNNECESSARY .DESKTOP ICONS
# ---------------------------
section "14. Hide unnecessary app drawer icons"
LOCAL_APPS_DIR="$HOME/.local/share/applications"
mkdir -p "$LOCAL_APPS_DIR"
HIDDEN_COUNT=0

for desktop_file in "${HIDDEN_DESKTOP_FILES[@]}"; do
    src="/usr/share/applications/$desktop_file"
    dst="$LOCAL_APPS_DIR/$desktop_file"
    [[ -f "$src" ]] || continue

    ERR_TMP="$(mktemp)"
    python3 - "$src" "$dst" <<'PYEOF' 2>"$ERR_TMP"
import sys

src, dst = sys.argv[1], sys.argv[2]
with open(src, "r", encoding="utf-8") as fp:
    lines = fp.read().splitlines()

out = []
in_entry = False
inserted = False
for line in lines:
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        if in_entry and not inserted:
            out.append("NoDisplay=true")
            inserted = True
        in_entry = (stripped == "[Desktop Entry]")
        out.append(line)
        continue
    if in_entry and stripped.startswith("NoDisplay="):
        continue
    out.append(line)

if in_entry and not inserted:
    out.append("NoDisplay=true")

with open(dst, "w", encoding="utf-8") as fp:
    fp.write("\n".join(out) + "\n")
PYEOF
    RC=$?
    if [[ "$RC" -eq 0 ]]; then
        ((HIDDEN_COUNT++))
    else
        [[ -s "$ERR_TMP" ]] && cat "$ERR_TMP" >&2
        log_issue "WARN" "Hide $desktop_file" "$RC" \
            "Could not create NoDisplay=true override for '$desktop_file' in $LOCAL_APPS_DIR." \
            "Check permissions on $LOCAL_APPS_DIR and add NoDisplay=true under [Desktop Entry]." \
            "$(tail -n 20 "$ERR_TMP" 2>/dev/null)"
    fi
    rm -f "$ERR_TMP"
done

if command -v update-desktop-database >/dev/null 2>&1; then
    run_logged "WARN" \
        "update-desktop-database returned an error while rebuilding launcher cache." \
        "Run manually: update-desktop-database ~/.local/share/applications" \
        update-desktop-database "$LOCAL_APPS_DIR"
fi
ok "Icons hidden in $LOCAL_APPS_DIR: $HIDDEN_COUNT."

# ---------------------------
# 15. PTYXIS IN NAUTILUS CONTEXT MENU
# ---------------------------
section "15. Configure 'Open in Ptyxis' in Nautilus"
NAUTILUS_EXT_DIR="$HOME/.local/share/nautilus-python/extensions"
if run_logged "ERROR" \
    "Could not create Nautilus extensions directory ($NAUTILUS_EXT_DIR)." \
    "Check permissions with: ls -la ~/.local/share" \
    mkdir -p "$NAUTILUS_EXT_DIR"; then

    cat <<'EOF' > "$NAUTILUS_EXT_DIR/open_in_ptyxis.py"
import subprocess
import gi

gi.require_version("Nautilus", "4.1")
from gi.repository import GObject, Nautilus


class OpenInPtyxisExtension(GObject.GObject, Nautilus.MenuProvider):
    def _open_ptyxis(self, _menu, path):
        subprocess.Popen(["ptyxis", "--new-window", f"--working-directory={path}"])

    def get_file_items(self, files):
        if len(files) != 1 or not files[0].is_directory():
            return []
        path = files[0].get_location().get_path()
        if not path:
            return []
        item = Nautilus.MenuItem(
            name="OpenInPtyxisExtension::open_folder",
            label="Open in Ptyxis",
            tip="Open this folder in Ptyxis",
        )
        item.connect("activate", self._open_ptyxis, path)
        return [item]

    def get_background_items(self, current_folder):
        path = current_folder.get_location().get_path()
        if not path:
            return []
        item = Nautilus.MenuItem(
            name="OpenInPtyxisExtension::open_background",
            label="Open in Ptyxis",
            tip="Open current directory in Ptyxis",
        )
        item.connect("activate", self._open_ptyxis, path)
        return [item]
EOF

    chmod 644 "$NAUTILUS_EXT_DIR/open_in_ptyxis.py"
    nautilus -q 2>/dev/null || true
    ok "Extension created at $NAUTILUS_EXT_DIR/open_in_ptyxis.py."
fi

# ---------------------------
# 16. CLI TOOLS (UV & TLDR CACHE)
# ---------------------------
section "16. Install CLI tools via uv and initialize tldr cache"
if command -v uv >/dev/null 2>&1; then
    run_logged "WARN" \
        "uv tool update-shell returned an error while updating your shell profile." \
        "Ensure 'export PATH=\"\$HOME/.local/bin:\$PATH\"' is present in ~/.bashrc." \
        uv tool update-shell

    export PATH="$HOME/.local/bin:$PATH"
    hash -r

    run_logged "ERROR" \
        "Failed to install yt-dlp via uv (network or PyPI error)." \
        "Retry manually: uv tool install --upgrade yt-dlp" \
        uv tool install --upgrade yt-dlp

    run_logged "ERROR" \
        "Failed to install gallery-dl via uv (network or PyPI error)." \
        "Retry manually: uv tool install --upgrade gallery-dl" \
        uv tool install --upgrade gallery-dl

    run_logged "ERROR" \
        "Failed to install instaloader (with browser_cookie3) via uv." \
        "Retry manually: uv tool install --upgrade --with=browser_cookie3 instaloader" \
        uv tool install --upgrade --with=browser_cookie3 instaloader

    hash -r
    ok "uv tool verification:"
    for tool in yt-dlp gallery-dl instaloader; do
        if command -v "$tool" >/dev/null 2>&1; then
            printf "  - %s: %s\n" "$tool" "$(command -v "$tool")"
        else
            log_issue "WARN" "command -v $tool" "1" \
                "'$tool' was not found in PATH yet." \
                "Open a new terminal or check ~/.local/bin/$tool."
        fi
    done
else
    log_issue "ERROR" "command -v uv" "1" \
        "uv is not installed; skipping yt-dlp, gallery-dl, and instaloader." \
        "Install with 'sudo pacman -S uv' and run the 'uv tool install' commands."
fi

if command -v tldr >/dev/null 2>&1; then
    if run_logged "WARN" \
        "Could not initialize the tldr page cache (temporary network or GitHub error)." \
        "Retry later with: tldr --update" \
        tldr --update; then
        ok "Initial tldr cache downloaded."
    fi
else
    log_issue "WARN" "command -v tldr" "1" \
        "tldr (tealdeer) not found in PATH; skipping initial cache download." \
        "Install with: sudo pacman -S tealdeer && tldr --update"
fi

# ---------------------------
# 17. DEPLOY CONFIGS, TEMPLATES & update-all FROM GITHUB REPO
# ---------------------------
section "17. Deploy configs, templates, and update-all from GitHub repo"

copy_dir_contents() {
    local src="$1"
    local dst="$2"
    if [[ -d "$src" ]]; then
        mkdir -p "$dst"
        if run_logged "ERROR" \
            "Failed to copy contents of '$src' to '$dst'." \
            "Check disk space with 'df -h ~' and verify permissions on '$src'." \
            cp -r --no-preserve=mode,ownership "$src"/. "$dst"/; then
            ok "Copied contents: $src -> $dst"
        fi
    else
        log_issue "WARN" "Check source directory $src" "1" \
            "Directory '$src' was not found in the repository; skipped copying to '$dst'." \
            "Verify the path in $REPO_URL."
    fi
}

if ensure_repo; then
    copy_dir_contents "$REPO_DIR/config/Templates" "$HOME/Templates"
    copy_dir_contents "$REPO_DIR/config/yt-dlp" "$HOME/.config/yt-dlp"

    if [[ -d "$REPO_DIR/config/MangoHud" ]]; then
        mkdir -p "$HOME/.config"
        if run_logged "ERROR" \
            "Failed to copy MangoHud config folder to ~/.config/." \
            "Copy manually: cp -r --no-preserve=mode,ownership '$REPO_DIR/config/MangoHud' ~/.config/" \
            cp -r --no-preserve=mode,ownership "$REPO_DIR/config/MangoHud" "$HOME/.config/"; then
            ok "Copied folder: $REPO_DIR/config/MangoHud -> $HOME/.config/MangoHud"
        fi
    else
        log_issue "WARN" "Check source directory $REPO_DIR/config/MangoHud" "1" \
            "MangoHud config directory was not found in the repository." \
            "Verify config/MangoHud exists in $REPO_URL."
    fi

    copy_dir_contents "$REPO_DIR/config/instaloader" "$HOME/.config/instaloader"

    UPDATE_ALL_SRC="$REPO_DIR/scripts/update-all"
    UPDATE_ALL_DST="$HOME/.local/bin/update-all"
    if [[ -f "$UPDATE_ALL_SRC" ]]; then
        mkdir -p "$HOME/.local/bin"
        if run_logged "ERROR" \
            "Failed to copy '$UPDATE_ALL_SRC' to '$UPDATE_ALL_DST'." \
            "Copy manually: cp --no-preserve=mode,ownership '$UPDATE_ALL_SRC' '$UPDATE_ALL_DST' && chmod 755 '$UPDATE_ALL_DST'" \
            cp --no-preserve=mode,ownership "$UPDATE_ALL_SRC" "$UPDATE_ALL_DST"; then
            if run_logged "ERROR" \
                "Failed to set executable permissions on '$UPDATE_ALL_DST'." \
                "Run manually: chmod 755 '$UPDATE_ALL_DST'" \
                chmod 755 "$UPDATE_ALL_DST"; then
                ok "Deployed: $UPDATE_ALL_SRC -> $UPDATE_ALL_DST (755)."
            fi
        fi
    else
        log_issue "WARN" "Check source file $UPDATE_ALL_SRC" "1" \
            "'$UPDATE_ALL_SRC' was not found in the repository." \
            "Verify scripts/update-all exists in $REPO_URL."
    fi
else
    log_issue "WARN" "Deploy repo files" "1" \
        "Skipped deploying configs, Templates, and update-all because the GitHub repo was unavailable." \
        "Clone $REPO_URL manually and copy config/* and scripts/update-all."
fi

# ---------------------------
# 18. CONFIGURE SYSTEMD-RESOLVED & NEXTDNS (FROM ~/.config/cachyos-local/nextdns.conf)
# ---------------------------
section "18. Configure systemd-resolved and NextDNS"
RESOLVED_CONF="/etc/systemd/resolved.conf"
NEXTDNS_CONFIGURED=false
NEXTDNS_LINES=""

if [[ -f "$NEXTDNS_FILE" ]]; then
    NEXTDNS_LINES="$(tr -d '\r' < "$NEXTDNS_FILE" | sed '/^[[:space:]]*\[Resolve\][[:space:]]*$/d')"
    if grep -qE '^[[:space:]]*DNS=' <<< "$NEXTDNS_LINES"; then
        NEXTDNS_CONFIGURED=true
    else
        log_issue "WARN" "Validate $NEXTDNS_FILE" "1" \
            "'$NEXTDNS_FILE' exists, but contains no active (uncommented) 'DNS=' line; leaving router DNS enabled." \
            "Add your active NextDNS 'DNS=...' line to $NEXTDNS_FILE (see examples/nextdns.conf.example)."
    fi
else
    info "No $NEXTDNS_FILE found; leaving router DNS enabled."
fi

if [[ "$NEXTDNS_CONFIGURED" == true ]]; then
    if [[ -f "$RESOLVED_CONF" ]]; then
        sudo cp "$RESOLVED_CONF" "${RESOLVED_CONF}.bak.$(date +%Y%m%d_%H%M%S)"
        ERR_TMP="$(mktemp)"
        sudo python3 - "$RESOLVED_CONF" "$NEXTDNS_LINES" <<'PYEOF' 2>"$ERR_TMP"
import re
import sys

path = sys.argv[1]
block_body = sys.argv[2].strip()
start_marker = "# >>> NEXTDNS_CONFIG >>>"
end_marker = "# <<< NEXTDNS_CONFIG <<<"

with open(path, "r", encoding="utf-8") as f:
    content = f.read()

pattern = re.compile(rf"\n?{re.escape(start_marker)}.*?{re.escape(end_marker)}\n?", re.DOTALL)
content = pattern.sub("\n", content)

managed_block = f"\n{start_marker}\n{block_body}\n{end_marker}\n"

if re.search(r"^\[Resolve\]\s*$", content, re.MULTILINE):
    content = re.sub(
        r"(^\[Resolve\]\s*$)",
        lambda m: m.group(1) + "\n" + managed_block,
        content,
        count=1,
        flags=re.MULTILINE,
    )
else:
    content = content.rstrip() + "\n\n[Resolve]\n" + managed_block

with open(path, "w", encoding="utf-8") as f:
    f.write(content)
PYEOF
        RC=$?
        if [[ "$RC" -eq 0 ]]; then
            ok "NextDNS lines from $NEXTDNS_FILE applied to $RESOLVED_CONF."
        else
            [[ -s "$ERR_TMP" ]] && cat "$ERR_TMP" >&2
            NEXTDNS_CONFIGURED=false
            log_issue "ERROR" "python3 update $RESOLVED_CONF" "$RC" \
                "Failed to update $RESOLVED_CONF with NextDNS configuration." \
                "Restore ${RESOLVED_CONF}.bak.* if needed and paste your lines under [Resolve] manually." \
                "$(tail -n 30 "$ERR_TMP" 2>/dev/null)"
        fi
        rm -f "$ERR_TMP"
    else
        NEXTDNS_CONFIGURED=false
        log_issue "ERROR" "Check $RESOLVED_CONF" "1" \
            "$RESOLVED_CONF was not found." \
            "Verify systemd installation and create $RESOLVED_CONF with a [Resolve] section."
    fi
fi

run_logged "ERROR" \
    "Failed to create /etc/NetworkManager/conf.d/dns.conf." \
    "Create it manually with '[main]\\ndns=systemd-resolved'." \
    bash -c "sudo mkdir -p /etc/NetworkManager/conf.d && printf '[main]\ndns=systemd-resolved\n' | sudo tee /etc/NetworkManager/conf.d/dns.conf >/dev/null"

run_logged "ERROR" \
    "Failed to enable or start systemd-resolved.service." \
    "Check with: sudo systemctl status systemd-resolved.service && sudo journalctl -u systemd-resolved" \
    sudo systemctl enable --now systemd-resolved.service

if [[ ! -L /etc/resolv.conf ]] || [[ "$(readlink -f /etc/resolv.conf)" != "/run/systemd/resolve/stub-resolv.conf" ]]; then
    if run_logged "ERROR" \
        "Failed to symlink /etc/resolv.conf -> /run/systemd/resolve/stub-resolv.conf." \
        "Run manually: sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf" \
        sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf; then
        ok "Symlink /etc/resolv.conf -> /run/systemd/resolve/stub-resolv.conf created."
    fi
fi

if [[ "$NEXTDNS_CONFIGURED" == true ]]; then
    run_logged "ERROR" \
        "Failed to restart systemd-resolved after writing NextDNS lines (check syntax in $NEXTDNS_FILE)." \
        "Inspect with: sudo journalctl -u systemd-resolved -n 30" \
        sudo systemctl restart systemd-resolved.service
fi

# ---------------------------
# 19. NETWORK CONFIG (OPTIONAL STATIC IP FROM ~/.config/cachyos-local/network.env)
# ---------------------------
section "19. Configure network settings"
USE_STATIC_IP=false

if load_kv_file "$NETWORK_ENV_FILE" STATIC_IP STATIC_PREFIX STATIC_GATEWAY LAN_SUBNET; then
    if [[ -n "$STATIC_IP" ]]; then
        if [[ -z "$STATIC_PREFIX" || -z "$STATIC_GATEWAY" ]]; then
            log_issue "ERROR" "Validate $NETWORK_ENV_FILE" "1" \
                "STATIC_IP is set in '$NETWORK_ENV_FILE', but STATIC_PREFIX and/or STATIC_GATEWAY are missing; keeping DHCP." \
                "Set STATIC_IP, STATIC_PREFIX, and STATIC_GATEWAY (see examples/network.env.example)."
        elif ! [[ "$STATIC_IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] \
          || ! [[ "$STATIC_GATEWAY" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] \
          || ! [[ "$STATIC_PREFIX" =~ ^[0-9]{1,2}$ ]] \
          || (( STATIC_PREFIX < 1 || STATIC_PREFIX > 32 )); then
            log_issue "ERROR" "Validate $NETWORK_ENV_FILE" "1" \
                "Invalid IPv4 format in '$NETWORK_ENV_FILE' ($STATIC_IP/$STATIC_PREFIX, GW $STATIC_GATEWAY); keeping DHCP." \
                "Fix values in $NETWORK_ENV_FILE (see examples/network.env.example)."
        else
            USE_STATIC_IP=true
            DISPLAY_HOST_IP="$STATIC_IP"
            if [[ -z "$LAN_SUBNET" ]]; then
                LAN_SUBNET="$(compute_cidr_from_ip "$STATIC_IP" "$STATIC_PREFIX" || true)"
            fi
        fi
    else
        info "$NETWORK_ENV_FILE found with no STATIC_IP set; keeping DHCP."
    fi
else
    info "No $NETWORK_ENV_FILE found; keeping DHCP."
fi

if [[ -n "$LAN_SUBNET" && ! "$LAN_SUBNET" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}/[0-9]{1,2}$ ]]; then
    log_issue "WARN" "Validate LAN_SUBNET" "1" \
        "Invalid LAN_SUBNET format ('$LAN_SUBNET'); falling back to auto-detection." \
        "Use IPv4 CIDR format such as 192.168.1.0/24 in $NETWORK_ENV_FILE."
    LAN_SUBNET=""
fi

if command -v nmcli >/dev/null 2>&1; then
    ACTIVE_CON="$(nmcli -t -f NAME,TYPE,DEVICE connection show --active | awk -F: '$2=="802-3-ethernet" || $2=="802-11-wireless" {print $1; exit}')"
    if [[ -n "$ACTIVE_CON" ]]; then
        NM_ARGS=()
        if [[ "$USE_STATIC_IP" == true ]]; then
            NM_ARGS+=(
                ipv4.method manual
                ipv4.addresses "${STATIC_IP}/${STATIC_PREFIX}"
                ipv4.gateway "$STATIC_GATEWAY"
            )
        fi
        if [[ "$NEXTDNS_CONFIGURED" == true ]]; then
            NM_ARGS+=(ipv4.ignore-auto-dns yes)
        fi

        if [[ "${#NM_ARGS[@]}" -gt 0 ]]; then
            if run_logged "ERROR" \
                "nmcli failed to modify connection '$ACTIVE_CON'." \
                "Check connection names with 'nmcli connection show' or adjust settings in GNOME Settings -> Network." \
                sudo nmcli connection modify "$ACTIVE_CON" "${NM_ARGS[@]}"; then
                if run_logged "ERROR" \
                    "nmcli updated '$ACTIVE_CON' but failed to bring it back up (possible IP conflict)." \
                    "Check 'ip a', 'nmcli device status', and your router DHCP range." \
                    sudo nmcli connection up "$ACTIVE_CON"; then
                    if [[ "$USE_STATIC_IP" == true ]]; then
                        ok "Static IP applied to '$ACTIVE_CON': ${STATIC_IP}/${STATIC_PREFIX} (GW: ${STATIC_GATEWAY})."
                    else
                        ok "Updated '$ACTIVE_CON' to ignore DHCP DNS (using NextDNS over DHCP)."
                    fi
                fi
            fi
        else
            ok "Keeping default DHCP settings on '$ACTIVE_CON'."
        fi
    else
        log_issue "WARN" "nmcli connection show --active" "1" \
            "No active Ethernet or Wi-Fi connection detected; skipped NetworkManager changes." \
            "Connect to your network and check: nmcli connection show"
    fi
else
    log_issue "ERROR" "command -v nmcli" "1" \
        "nmcli (NetworkManager) is not available." \
        "Check with: systemctl status NetworkManager"
fi

if [[ -z "$LAN_SUBNET" || "$DISPLAY_HOST_IP" == "<YOUR_IP>" ]]; then
    DETECTED_NET="$(detect_active_ipv4_info || true)"
    if [[ -n "$DETECTED_NET" ]]; then
        DET_IP="${DETECTED_NET%%|*}"
        DET_SUBNET="${DETECTED_NET##*|}"
        [[ "$DISPLAY_HOST_IP" == "<YOUR_IP>" && -n "$DET_IP" ]] && DISPLAY_HOST_IP="$DET_IP"
        if [[ -z "$LAN_SUBNET" && "$DET_SUBNET" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}/[0-9]{1,2}$ ]]; then
            LAN_SUBNET="$DET_SUBNET"
            info "Auto-detected LAN subnet: $LAN_SUBNET (host IP: $DISPLAY_HOST_IP)"
        fi
    fi
fi

# ---------------------------
# 20. UFW RULES FOR GSCONNECT (1714:1764 TCP/UDP ON LAN)
# ---------------------------
section "20. Configure UFW firewall for GSConnect"
if command -v ufw >/dev/null 2>&1; then
    if [[ -n "$LAN_SUBNET" ]]; then
        run_logged "ERROR" \
            "Failed to add GSConnect TCP 1714:1764 UFW rule." \
            "Run manually: sudo ufw allow from $LAN_SUBNET to any port 1714:1764 proto tcp comment 'GSConnect TCP (LAN)'" \
            sudo ufw allow from "$LAN_SUBNET" to any port 1714:1764 proto tcp comment 'GSConnect TCP (LAN)'

        run_logged "ERROR" \
            "Failed to add GSConnect UDP 1714:1764 UFW rule." \
            "Run manually: sudo ufw allow from $LAN_SUBNET to any port 1714:1764 proto udp comment 'GSConnect UDP (LAN)'" \
            sudo ufw allow from "$LAN_SUBNET" to any port 1714:1764 proto udp comment 'GSConnect UDP (LAN)'

        if sudo ufw status 2>/dev/null | grep -q "Status: active"; then
            if run_logged "ERROR" \
                "Failed to reload UFW after adding GSConnect rules." \
                "Check with: sudo ufw status verbose && sudo ufw reload" \
                sudo ufw reload; then
                ok "GSConnect rules (1714:1764 TCP/UDP from $LAN_SUBNET) applied and UFW reloaded."
            fi
        else
            ok "GSConnect rules added (UFW is currently inactive; rules will apply once enabled)."
        fi
    else
        log_issue "WARN" "GSConnect UFW subnet" "1" \
            "Could not determine LAN_SUBNET; skipped GSConnect UFW rules to avoid exposing ports globally." \
            "Set LAN_SUBNET in $NETWORK_ENV_FILE or allow your subnet manually: sudo ufw allow from <SUBNET> to any port 1714:1764 proto tcp/udp"
    fi
else
    log_issue "WARN" "command -v ufw" "1" \
        "ufw is not installed; skipped GSConnect port rules." \
        "Install ufw if desired and allow 1714:1764 TCP/UDP from your LAN subnet."
fi

# ---------------------------
# 21. LOCAL SEARXNG (FROM GITHUB REPO)
# ---------------------------
section "21. Install and configure local SearXNG (Docker)"
if ensure_repo && [[ -f "$REPO_DIR/scripts/setup-searxng.sh" ]]; then
    if run_logged "ERROR" \
        "Local SearXNG installation or verification failed via scripts/setup-searxng.sh." \
        "Check 'sudo docker logs searxng' and 'sudo iptables -L DOCKER-USER -n -v', or run: bash '$REPO_DIR/scripts/setup-searxng.sh'" \
        env LAN_SUBNET="$LAN_SUBNET" HOST_IP="$DISPLAY_HOST_IP" bash "$REPO_DIR/scripts/setup-searxng.sh"; then
        ok "Local SearXNG installed and verified."
    fi
else
    log_issue "WARN" "Check scripts/setup-searxng.sh" "1" \
        "Skipped SearXNG setup because the repository or scripts/setup-searxng.sh was not found." \
        "Verify scripts/setup-searxng.sh exists in $REPO_URL and run it manually."
fi

# ---------------------------
# 22. GNOME SETTINGS, EXTENSIONS & POWER MODE
# ---------------------------
section "22. Configure GNOME settings, extensions, and power mode"

if command -v powerprofilesctl >/dev/null 2>&1; then
    if powerprofilesctl list 2>/dev/null | grep -q 'performance:'; then
        if run_logged "WARN" \
            "Could not set power profile to 'performance' with powerprofilesctl." \
            "Check 'systemctl status power-profiles-daemon' (or tuned-ppd) and retry: powerprofilesctl set performance" \
            powerprofilesctl set performance; then
            ok "Power Mode set to: performance."
        fi
    else
        log_issue "WARN" "powerprofilesctl list" "1" \
            "Your CPU/platform driver does not expose a 'performance' profile via powerprofilesctl." \
            "Check scaling driver with: cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver"
    fi
else
    log_issue "WARN" "command -v powerprofilesctl" "1" \
        "powerprofilesctl is not installed; skipping Power Mode change." \
        "Install 'power-profiles-daemon' or configure it in GNOME Settings -> Power."
fi

if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] && command -v gsettings >/dev/null 2>&1; then
    # Night Light: 18:30 (18.5) to 05:00 (5.0), 2700 K
    run_logged "ERROR" "Failed to enable night-light-enabled." "Check GNOME Settings -> Displays -> Night Light." \
        gsettings set org.gnome.settings-daemon.plugins.color night-light-enabled true
    run_logged "ERROR" "Failed to disable automatic night light schedule." "Check GNOME Settings -> Displays -> Night Light." \
        gsettings set org.gnome.settings-daemon.plugins.color night-light-schedule-automatic false
    run_logged "ERROR" "Failed to set night light start time (18:30)." "Check org.gnome.settings-daemon.plugins.color." \
        gsettings set org.gnome.settings-daemon.plugins.color night-light-schedule-from 18.5
    run_logged "ERROR" "Failed to set night light end time (05:00)." "Check org.gnome.settings-daemon.plugins.color." \
        gsettings set org.gnome.settings-daemon.plugins.color night-light-schedule-to 5.0
    run_logged "ERROR" "Failed to set night light temperature (${NIGHT_LIGHT_TEMP} K)." "Check night-light-temperature via gsettings/dconf." \
        gsettings set org.gnome.settings-daemon.plugins.color night-light-temperature "$NIGHT_LIGHT_TEMP"
    ok "Night Light configured: 18:30 - 05:00 at ${NIGHT_LIGHT_TEMP} K."

    # Minimize & maximize buttons on the right
    if run_logged "ERROR" \
        "Failed to enable minimize/maximize titlebar buttons." \
        "Enable them in GNOME Tweaks -> Windows -> Titlebar Buttons." \
        gsettings set org.gnome.desktop.wm.preferences button-layout ':minimize,maximize,close'; then
        ok "Minimize/maximize buttons enabled on the right."
    fi

    # Papirus-Dark icon theme
    if run_logged "ERROR" \
        "Failed to set Papirus-Dark icon theme." \
        "Verify 'papirus-icon-theme' is installed and set it in GNOME Tweaks -> Appearance." \
        gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark'; then
        ok "Icon theme set to Papirus-Dark."
    fi

    # Enable GNOME extensions via gsettings (avoids Wayland 'does not exist' before reboot)
    run_logged "ERROR" \
        "Failed to set org.gnome.shell disable-user-extensions to false." \
        "Enable user extensions inside Extension Manager." \
        gsettings set org.gnome.shell disable-user-extensions false

    ERR_TMP="$(mktemp)"
    python3 - "${GNOME_EXTENSIONS_ENABLE[@]}" <<'PYEOF' 2>"$ERR_TMP"
import ast
import subprocess
import sys

desired = sys.argv[1:]
schema = "org.gnome.shell"
key = "enabled-extensions"

raw = subprocess.check_output(["gsettings", "get", schema, key], text=True).strip()
enabled = [] if raw.startswith("@as ") else ast.literal_eval(raw)

for uuid in desired:
    if uuid not in enabled:
        enabled.append(uuid)

subprocess.check_call(["gsettings", "set", schema, key, str(enabled)])
PYEOF
    RC=$?
    if [[ "$RC" -eq 0 ]]; then
        ok "Extensions registered in enabled-extensions (AppIndicator & GSConnect; active after reboot)."
        for ext_uuid in "${GNOME_EXTENSIONS_ENABLE[@]}"; do
            if gnome-extensions list 2>/dev/null | grep -qx "$ext_uuid"; then
                gnome-extensions enable "$ext_uuid" 2>/dev/null || true
            fi
        done
    else
        [[ -s "$ERR_TMP" ]] && cat "$ERR_TMP" >&2
        log_issue "ERROR" "python3 enable GNOME extensions" "$RC" \
            "Failed to update org.gnome.shell enabled-extensions." \
            "Enable them via Extension Manager or after reboot with: gnome-extensions enable <uuid>" \
            "$(tail -n 20 "$ERR_TMP" 2>/dev/null)"
    fi
    rm -f "$ERR_TMP"

    # Custom shortcuts (idempotent, preserves existing shortcuts)
    DOWNLOAD_DIR="$(xdg-user-dir DOWNLOAD 2>/dev/null || echo "$HOME/Downloads")"
    ERR_TMP="$(mktemp)"
    python3 - "$DOWNLOAD_DIR" <<'PYEOF' 2>"$ERR_TMP"
import ast
import subprocess
import sys

download_dir = sys.argv[1]
schema = "org.gnome.settings-daemon.plugins.media-keys"
key = "custom-keybindings"
base_path = "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings"

desired = [
    ("Open Downloads", f'nautilus "{download_dir}"', "<Super>e"),
    ("Suspend System", "systemctl suspend", "<Shift><Super>l"),
    ("Open Terminal (Ptyxis)", "ptyxis", "<Super>Return"),
]

raw = subprocess.check_output(["gsettings", "get", schema, key], text=True).strip()
paths = [] if raw.startswith("@as ") else ast.literal_eval(raw)

def get_prop(path, prop):
    rel = f"{schema}.custom-keybinding:{path}"
    return subprocess.check_output(["gsettings", "get", rel, prop], text=True).strip().strip("'")

def set_props(path, name, cmd, binding):
    rel = f"{schema}.custom-keybinding:{path}"
    subprocess.check_call(["gsettings", "set", rel, "name", name])
    subprocess.check_call(["gsettings", "set", rel, "command", cmd])
    subprocess.check_call(["gsettings", "set", rel, "binding", binding])

existing_by_name = {get_prop(p, "name"): p for p in paths}

idx = 0
for name, cmd, binding in desired:
    if name in existing_by_name:
        set_props(existing_by_name[name], name, cmd, binding)
    else:
        while f"{base_path}/custom{idx}/" in paths:
            idx += 1
        new_path = f"{base_path}/custom{idx}/"
        set_props(new_path, name, cmd, binding)
        paths.append(new_path)

subprocess.check_call(["gsettings", "set", schema, key, str(paths)])
PYEOF
    RC=$?
    if [[ "$RC" -eq 0 ]]; then
        ok "Custom shortcuts configured (Super+E, Shift+Super+L, Super+Enter)."
    else
        [[ -s "$ERR_TMP" ]] && cat "$ERR_TMP" >&2
        log_issue "ERROR" "python3 configure GNOME custom-keybindings" "$RC" \
            "Failed to configure custom shortcuts (Super+E, Shift+Super+L, Super+Enter)." \
            "Add them manually in GNOME Settings -> Keyboard -> View and Customize Shortcuts -> Custom Shortcuts." \
            "$(tail -n 30 "$ERR_TMP" 2>/dev/null)"
    fi
    rm -f "$ERR_TMP"
else
    log_issue "WARN" "Check DBUS_SESSION_BUS_ADDRESS / gsettings" "1" \
        "No active graphical D-Bus session detected; skipped GNOME gsettings tweaks." \
        "Run this script from a terminal opened inside GNOME (not TTY or SSH)."
fi

# ---------------------------
# FINAL SUMMARY
# ---------------------------
section "FINAL SUMMARY"
if [[ "$SELECTED_GPU_STACK" == "rocm" ]]; then
    GPU_VERIFY_CMD="echo \$HSA_OVERRIDE_GFX_VERSION && rocminfo | grep -E 'Name:|gfx'"
elif [[ "$SELECTED_GPU_STACK" == "cuda" ]]; then
    GPU_VERIFY_CMD="nvidia-smi && nvcc --version"
else
    GPU_VERIFY_CMD="(no ROCm/CUDA stack selected)"
fi

cat <<EOF
1. Reboot your system to fully apply:
   - bash (/usr/bin/bash) as the default login shell session-wide.
   - GPU stack (${SELECTED_GPU_STACK}, HSA override: ${APPLIED_HSA_OVERRIDE}) & groups.
   - 'docker' group (run docker / docker compose without sudo).
   - GNOME extensions (AppIndicator & GSConnect), Flatpak menu entries, and hidden icons.
2. Verify GPU, Docker, UFW, DNS, and extensions after reboot:
   ${GPU_VERIFY_CMD}
   docker info && docker compose version
   sudo ufw status verbose && sudo iptables -L DOCKER-USER -n -v
   resolvectl status
   gnome-extensions list --enabled
3. Steam first-game crash tip (Valve issue #14001):
   If Steam crashes on your first download with an empty library, install
   Steam Linux Runtime 4.0 first: steam steam://install/4183110
4. Zed CLI binary:
   Arch Linux packages Zed's CLI as 'zeditor' (to avoid conflicting with zfs-utils).
5. Docker + UFW security note:
   Published container ports can bypass UFW's INPUT chain. Bind local-only services
   to 127.0.0.1:PORT:PORT or filter them in /etc/ufw/after.rules (DOCKER-USER).
6. Local SearXNG:
   Local: http://localhost:8888  |  LAN: http://${DISPLAY_HOST_IP}:8888
   JSON:  http://localhost:8888/search?q=test&format=json
7. Future updates:
   Run 'update-all' (or 'update-all --rate-mirrors --clean').
   All logs are saved under ~/Documents/Logs/.
8. Koharu on AMD/Wayland:
   If the window opens black, launch it with: WGPU_BACKEND=vulkan
EOF
ok "Post-install script finished!"