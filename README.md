# CachyOS Post-Install & Setup (GNOME)

Personal, idempotent automation scripts and dotfiles for a minimal CachyOS GNOME workstation.

**Reference Hardware**
- CPU: AMD Ryzen 5 5600
- GPU: AMD Radeon RX 6600 (ROCm)
- RAM: 32 GB DDR4
- Locale: English (USA) | Timezone: `America/Mexico_City`

## Repository Structure

```text
cachyos-setup/
├── README.md
├── config/
│   ├── instaloader/
│   ├── MangoHud/
│   ├── Templates/
│   └── yt-dlp/
└── scripts/
    ├── post_install_cachyos.sh   # Full post-installation automation
    ├── setup-searxng.sh          # Local SearXNG container (AI-agent friendly)
    └── update-all                # All-in-one system & tool updater
```

## Local Secrets & Machine-Specific Values (Not Stored in This Repo)

- **Storage partition UUID (Option B):** Not hardcoded in this public repository. Pass it via environment variable (`STORAGE_UUID=<UUID> ./scripts/post_install_cachyos.sh`) or enter it interactively when prompted (the script displays `lsblk -f`). Leave empty to skip mounting `/mnt/Almacenamiento`.
- **`/mnt/Almacenamiento/nextdns`:** Plain-text file containing your NextDNS directives for `/etc/systemd/resolved.conf`:
  ```ini
  DNS=45.90.28.0#<YOUR_ID>.dns.nextdns.io 45.90.30.0#<YOUR_ID>.dns.nextdns.io
  DNSOverTLS=yes
  Domains=~.
  ```
  If this file is missing or has no active `DNS=` line, the script keeps router DNS enabled so connectivity is never broken.

> **Never commit** `cookies*.txt`, `session-*`, `archive.txt`, `*.log`, `*.bak*`, `*.env`, NextDNS IDs, partition UUIDs, or SearXNG `settings.yml` containing a real `secret_key`.

## Quick Start (Fresh CachyOS Install)

1. Install CachyOS with GNOME (English USA).
2. Clone this repository and run the post-install script **as your regular user (do NOT use `sudo`) inside an active GNOME session**:
   ```bash
   git clone https://github.com/Tbpee/cachyos-setup.git ~/cachyos-setup
   chmod +x ~/cachyos-setup/scripts/*.sh ~/cachyos-setup/scripts/update-all
   ~/cachyos-setup/scripts/post_install_cachyos.sh
   ```
   *(Optional non-interactive mount: `STORAGE_UUID=<YOUR_UUID> ~/cachyos-setup/scripts/post_install_cachyos.sh`)*
3. Reboot when finished so `bash`, user groups (`render`, `video`, `docker`), `HSA_OVERRIDE_GFX_VERSION=10.3.0`, GNOME extensions, and Flatpak menu entries take full effect.

Execution logs are saved under `~/Documents/Logs/`.

## What Gets Configured

- **Shell & System:** Switches default login shell to `bash`, updates system (`pacman -Syu`), installs/verifies `paru`, mounts `/mnt/Almacenamiento` (`ntfs3`), sets static IP `192.168.100.99/24` (gateway `192.168.100.1`), applies NextDNS to `/etc/systemd/resolved.conf`, and opens UFW ports `1714:1764` (TCP/UDP) on `192.168.100.0/24` for GSConnect.
- **Software Priority:** `pacman` (`cachyos`/`extra`/`multilib`) → official upstream AUR → Flatpak (Flathub) → AppImage (via Gear Lever) → community AUR.
  - Key packages: `steam`, `gamescope`, `goverlay`, `heroic-games-launcher-bin`, `gamemode` (+ `lib32`), `rocm-hip-sdk`, `rocm-opencl-sdk`, `docker` + `docker-compose` + `docker-buildx`, `zed` (CLI binary: `zeditor`), `opencode-desktop`, `firefox`, `brave-bin`, `euro-office-bin`, `krita`, `celluloid`, `qbittorrent`, `bleachbit`, `dopamine-official`, `zapfast-bin`, `ProtonPlus`, `Gear Lever`, `Apostrophe` (Flatpak), and `Koharu` (AppImage).
  - CLI tools via `uv`: `yt-dlp`, `gallery-dl`, `instaloader` (with `browser_cookie3`).
  - Maintenance tools: `pacman-contrib` (`paccache`, `pacdiff`), `tealdeer` (`tldr`), `fwupd`, `ncdu`.
- **Fonts:** Installed directly via `pacman` (`ttf-roboto`, `ttf-montserrat`) and AUR (`ttf-comfortaa`, `ttf-ms-fonts`, `ttf-vista-fonts`). No fonts are stored in this repository.
- **Debloat & Protection:** Marks all requested packages (including `flatpak`, `malcontent`, and `gst-plugins-base`) as `--asexplicit` before removing non-vital CachyOS/GNOME/printing bloat with `pacman -Rns`, and hides noisy utility `.desktop` launchers (`cmake-gui`, `lstopo`, `vkcube`, `qv4l2`, `jconsole`, `jshell`, etc.) in `~/.local/share/applications/`.
- **GNOME & Extensions:** Installs and enables **AppIndicator** (`extra`) and **GSConnect** (AUR), adds *Open in Ptyxis* to Nautilus (`nautilus-python` API 4.1), sets `Papirus-Dark`, enables minimize/maximize buttons on the right, configures Night Light (`18:30`–`05:00`, `2700 K`), sets Power Mode to `performance`, and adds custom shortcuts (`Super+E` Downloads, `Shift+Super+L` Suspend, `Super+Enter` Ptyxis).
- **SearXNG:** Deployed via `scripts/setup-searxng.sh` using `ghcr.io/searxng/searxng:latest` on port `8888` with `html`/`json`/`csv`/`rss` enabled, `limiter: false`, and `DOCKER-USER` firewall rules restricting access to `localhost`, LAN (`192.168.100.0/24`), and local Docker bridges.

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
- **Windows Dual-Boot:** Disable Windows *Fast Startup* before mounting `/mnt/Almacenamiento` with `ntfs3`.
- **Koharu on AMD/Wayland:** If the window opens black, launch it with `WGPU_BACKEND=vulkan`.
- **systemd updates:** Watch for `/etc/systemd/resolved.conf.pacnew` after updates so your NextDNS block is preserved.