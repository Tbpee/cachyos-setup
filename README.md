# CachyOS Post-Install & Setup (GNOME)

Personal, idempotent automation scripts and dotfiles for a minimal CachyOS GNOME workstation.

**Reference Hardware**
- CPU: AMD Ryzen 5 5600
- GPU: AMD Radeon RX 6600 (ROCm)
- RAM: 32 GB DDR4
- Locale: English (USA) | Timezone: `America/Mexico_City`

## Repository Structure

```text
.
├── README.md
├── .gitignore
├── scripts/
│   ├── post_install_cachyos.sh   # Full post-installation automation
│   ├── update-all                # All-in-one system & tool updater
│   └── setup-searxng.sh          # Local SearXNG container (AI-agent friendly)
└── config/
    ├── yt-dlp/
    ├── MangoHud/
    ├── instaloader/
    └── Templates/