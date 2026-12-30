# CachyOS Post-Install & Setup (GNOME)

Generic, idempotent automation scripts and dotfiles for a minimal CachyOS GNOME workstation. All machine-specific settings (extra disks, NextDNS, static IP, GPU overrides) live outside this repository in `~/.config/cachyos-local/`.

## Repository Structure

```text
cachyos-setup/
├── README.md
├── .gitignore
├── config/
│   ├── instaloader/
│   ├── MangoHud/
│   ├── Templates/
│   └── yt-dlp/
├── examples/
│   ├── fstab.local.example       # Template for extra /etc/fstab entries
│   ├── gpu.env.example           # Optional override for GPU stack / HSA_OVERRIDE_GFX_VERSION
│   ├── network.env.example       # Template for optional static IPv4 & LAN subnet
│   └── nextdns.conf.example      # Template for NextDNS directives
└── scripts/
    ├── post_install_cachyos.sh   # Full post-installation automation
    ├── setup-searxng.sh          # Local SearXNG container (AI-agent friendly)
    └── update-all                # All-in-one system & tool updater
```

## Optional Machine-Specific Config (`~/.config/cachyos-local/`)

Every file below is **optional**. If omitted, the script skips extra mounts, keeps router DNS, uses DHCP (auto-detecting the active LAN subnet for GSConnect and SearXNG), and auto-detects your GPU compute stack.

```bash
mkdir -p ~/.config/cachyos-local
chmod 700 ~/.config/cachyos-local
cp examples/nextdns.conf.example ~/.config/cachyos-local/nextdns.conf
cp examples/fstab.local.example  ~/.config/cachyos-local/fstab.local
cp examples/network.env.example  ~/.config/cachyos-local/network.env
cp examples/gpu.env.example      ~/.config/cachyos-local/gpu.env
chmod 600 ~/.config/cachyos-local/nextdns.conf
```

- **`fstab.local`:** Standard `fstab(5)` lines (any filesystem: `ntfs3`, `ext4`, `btrfs`, `exfat`, etc.). Mount points are created automatically, duplicates are skipped, and the merged table is validated with `sudo findmnt --verify --tab-file` **before** modifying `/etc/fstab`.
- **`nextdns.conf`:** Your `DNS=`, `DNSOverTLS=`, and `Domains=` directives for `/etc/systemd/resolved.conf`. Only applied (along with `ipv4.ignore-auto-dns=yes`) if an active `DNS=` line is found.
- **`network.env`:** Optional `STATIC_IP`, `STATIC_PREFIX`, `STATIC_GATEWAY`, and `LAN_SUBNET`. Parsed safely without `eval`/`source`. Leave `STATIC_IP` empty to keep DHCP.
- **`gpu.env`:** Optional manual override for `GPU_COMPUTE_STACK` (`auto`/`rocm`/`cuda`/`none`) and `HSA_OVERRIDE_GFX_VERSION` (`auto`/`none`/`X.Y.Z`).

> **Never commit** your real `nextdns.conf`, `fstab.local`, `network.env`, `gpu.env`, `cookies*.txt`, `session-*`, `archive.txt`, `*.log`, `*.bak*`, or SearXNG `settings.yml` containing a real `secret_key`.

## Quick Start (Fresh CachyOS Install)

1. Install CachyOS with GNOME (choose your timezone and locale during installation).
2. Clone this repository, optionally populate `~/.config/cachyos-local/`, and run **as your regular user (do NOT use `sudo`) inside an active GNOME session**:
   ```bash
   git clone https://github.com/Tbpee/cachyos-setup.git ~/cachyos-setup
   chmod +x ~/cachyos-setup/scripts/*.sh ~/cachyos-setup/scripts/update-all
   ~/cachyos-setup/scripts/post_install_cachyos.sh
   ```
3. Reboot when finished so `bash`, user groups (`render`, `video`, `docker`), GPU environment variables, GNOME extensions, and Flatpak menu entries take full effect.

Execution logs are saved under `~/Documents/Logs/`.

## What Gets Configured

- **Shell & System:** Switches default login shell to `bash`, updates system (`pacman -Syu`), installs/verifies `paru`, validates and applies `fstab.local`, applies `nextdns.conf` to `/etc/systemd/resolved.conf`, applies optional static IP from `network.env` (otherwise DHCP), and opens UFW ports `1714:1764` (TCP/UDP) on the configured/detected LAN subnet for GSConnect.
- **Auto-Detected GPU Compute Stack:**
  - **NVIDIA (`0x10de`):** Installs `cuda` (leaving kernel modules to CachyOS `chwd`), verifies `nvidia-smi`, and removes any stale `HSA_OVERRIDE_GFX_VERSION` from `/etc/environment`. *(Install `cudnn` separately if needed for ML/PyTorch).*
  - **AMD (`0x1002`):** Installs `rocm-hip-sdk` + `rocm-opencl-sdk`, adds user to `render`/`video`, selects the highest-VRAM KFD GPU node, sets `HSA_OVERRIDE_GFX_VERSION=10.3.0` only for `gfx1031`–`gfx1036`, and **removes** it for natively supported targets (`gfx1030`, `gfx1100`–`gfx1103`, `gfx1150`–`gfx1152`, `gfx1200`, `gfx1201`, `gfx908`, `gfx90a`, `gfx942`, `gfx950`) or older targets where overrides are unreliable.
  - **Intel / Other:** Skips both ROCm and CUDA and removes any stale `HSA_OVERRIDE_GFX_VERSION`.
- **Software Priority:** `pacman` (`cachyos`/`extra`/`multilib`) → official upstream AUR → Flatpak (Flathub) → AppImage (via Gear Lever) → community AUR.
  - Key packages: `steam`, `gamescope`, `goverlay`, `heroic-games-launcher-bin`, `gamemode` (+ `lib32`), `docker` + `docker-compose` + `docker-buildx`, `zed` (CLI binary: `zeditor`), `opencode-desktop`, `firefox`, `brave-bin`, `euro-office-bin`, `krita`, `celluloid`, `qbittorrent`, `bleachbit`, `dopamine-official`, `zapfast-bin`, `ProtonPlus`, `Gear Lever`, `Apostrophe` (Flatpak), and `Koharu` (AppImage).
  - CLI tools via `uv`: `yt-dlp`, `gallery-dl`, `instaloader` (with `browser_cookie3`).
  - Maintenance tools: `pacman-contrib` (`paccache`, `pacdiff`), `tealdeer` (`tldr`), `fwupd`, `ncdu`.
- **Fonts:** Installed directly via `pacman` (`ttf-roboto`, `ttf-montserrat`) and AUR (`ttf-comfortaa`, `ttf-ms-fonts`, `ttf-vista-fonts`). No fonts are stored in this repository.
- **Debloat & Protection:** Marks all requested packages (including `flatpak`, `malcontent`, `gst-plugins-base`, and the detected GPU SDK) as `--asexplicit` before removing non-vital CachyOS/GNOME/printing bloat with `pacman -Rns`, and hides noisy utility `.desktop` launchers (`cmake-gui`, `lstopo`, `vkcube`, `qv4l2`, `jconsole`, `jshell`, etc.) in `~/.local/share/applications/`.
- **GNOME & Extensions:** Installs and enables **AppIndicator** (`extra`) and **GSConnect** (AUR), adds *Open in Ptyxis* to Nautilus (`nautilus-python` API 4.1), sets `Papirus-Dark`, enables minimize/maximize buttons on the right, configures Night Light (`18:30`–`05:00`, `2700 K`), sets Power Mode to `performance`, and adds custom shortcuts (`Super+E` Downloads, `Shift+Super+L` Suspend, `Super+Enter` Ptyxis).
- **SearXNG:** Deployed via `scripts/setup-searxng.sh` using `ghcr.io/searxng/searxng:latest` on port `8888` with `html`/`json`/`csv`/`rss` enabled, `limiter: false`, and `DOCKER-USER` firewall rules restricting access to `localhost`, the LAN subnet, and local Docker bridges (falls back to `127.0.0.1:8888` only if UFW or a LAN subnet is unavailable).

## Updating Everything

Deployed automatically to `~/.local/bin/update-all`. Run from any terminal:

```bash
update-all                         # Standard update (paru, Flatpak, uv, Docker, tldr, checks)
update-all --rate-mirrors --clean  # Also re-rates CachyOS mirrors and prunes old caches
```

After `update-all` pulls a newer SearXNG image, recreate the container to apply it:

```bash
cd ~/searxng && docker compose up -d
```

## Known Notes & Tips

- **Zed CLI binary:** Arch Linux renames `zed` to `zeditor` to avoid conflicting with `zfs-utils`.
- **Steam first-download crash (`#14001`):** If Steam crashes with `SIGABRT` when installing your first game on an empty library, install **Steam Linux Runtime 4.0** (`steam steam://install/4183110`) first, then install your game.
- **Docker + UFW:** Published container ports can bypass UFW's `INPUT` chain. Bind local-only services to `127.0.0.1:PORT:PORT` or filter them in `/etc/ufw/after.rules` (`DOCKER-USER`).
- **Windows Dual-Boot:** Disable Windows *Fast Startup* before mounting NTFS drives with `ntfs3`.
- **Koharu on AMD/Wayland:** If the window opens black, launch it with `WGPU_BACKEND=vulkan`.
- **systemd updates:** Watch for `/etc/systemd/resolved.conf.pacnew` after updates so your NextDNS block is preserved.