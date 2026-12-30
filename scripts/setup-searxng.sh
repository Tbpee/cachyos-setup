#!/usr/bin/env bash
# =============================================================================
# Local SearXNG Deployment in Docker (AI-agent friendly)
# - Port: 8888 (restricted to localhost, LAN 192.168.100.0/24 & local Docker)
# - JSON, CSV & RSS enabled | limiter & public_instance disabled
# Run as your regular user (DO NOT use sudo).
# =============================================================================

set -uo pipefail

# ---------------------------
# CONFIGURABLE VARIABLES
# ---------------------------
SEARXNG_DIR="$HOME/searxng"
SEARXNG_PORT="8888"
LAN_SUBNET="192.168.100.0/24"
SEARXNG_IMAGE="ghcr.io/searxng/searxng:latest"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
ok()   { printf "${GREEN}[ OK ]${NC} %s\n" "$*"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$*"; }
err()  { printf "${RED}[ERR ]${NC} %s\n" "$*" >&2; }

if [[ "$EUID" -eq 0 ]]; then
    err "DO NOT run this script as root or with sudo."
    exit 1
fi

# ---------------------------
# 1. VERIFY DOCKER & COMPOSE
# ---------------------------
if ! command -v docker >/dev/null 2>&1; then
    err "Docker is not installed."
    exit 1
fi

DOCKER_CMD=()
if docker info >/dev/null 2>&1; then
    DOCKER_CMD=(docker)
elif sudo docker info >/dev/null 2>&1; then
    DOCKER_CMD=(sudo docker)
else
    err "Docker daemon is not responding (is docker.service running?)."
    exit 1
fi

if ! "${DOCKER_CMD[@]}" compose version >/dev/null 2>&1; then
    err "The 'docker compose' plugin is not available."
    exit 1
fi

# ---------------------------
# 2. CREATE DIRECTORIES & CONFIGURATION
# ---------------------------
CONFIG_DIR="$SEARXNG_DIR/core-config"
mkdir -p "$CONFIG_DIR"

SETTINGS_FILE="$CONFIG_DIR/settings.yml"
if [[ -f "$SETTINGS_FILE" ]] || sudo test -f "$SETTINGS_FILE"; then
    info "Existing $SETTINGS_FILE found; keeping your current configuration."
else
    if command -v openssl >/dev/null 2>&1; then
        SECRET_KEY="$(openssl rand -hex 32)"
    else
        SECRET_KEY="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
    fi

    cat <<EOF > "$SETTINGS_FILE"
# Local SearXNG configuration tuned for AI agents
use_default_settings: true

general:
  debug: false
  instance_name: "SearXNG Local"

search:
  safe_search: 0
  autocomplete: ""
  default_lang: "auto"
  formats:
    - html
    - json
    - csv
    - rss

server:
  secret_key: "${SECRET_KEY}"
  base_url: false
  limiter: false
  public_instance: false
  image_proxy: false
  method: "GET"

valkey:
  url: false
EOF
    chmod 640 "$SETTINGS_FILE"
    ok "Generated $SETTINGS_FILE (JSON/CSV/RSS enabled, limiter disabled)."
fi

# Silences missing limiter.toml log warning even while limiter: false
LIMITER_FILE="$CONFIG_DIR/limiter.toml"
if [[ ! -f "$LIMITER_FILE" ]] && ! sudo test -f "$LIMITER_FILE"; then
    cat <<EOF > "$LIMITER_FILE"
# Limiter is disabled (server.limiter: false in settings.yml).
# If you ever enable it with Valkey, these entries exempt your local networks:
#
# [botdetection.ip_lists]
# pass_ip = [
#   '127.0.0.0/8',
#   '${LAN_SUBNET}',
#   '172.16.0.0/12',
# ]
EOF
    chmod 644 "$LIMITER_FILE"
fi

# ---------------------------
# 3. GENERATE docker-compose.yml
# ---------------------------
COMPOSE_FILE="$SEARXNG_DIR/docker-compose.yml"
cat <<EOF > "$COMPOSE_FILE"
services:
  searxng:
    image: ${SEARXNG_IMAGE}
    container_name: searxng
    restart: unless-stopped
    ports:
      - "${SEARXNG_PORT}:8080"
    volumes:
      - ./core-config:/etc/searxng:rw
      - core-data:/var/cache/searxng:rw
    environment:
      - SEARXNG_LIMITER=false
      - SEARXNG_PUBLIC_INSTANCE=false
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

volumes:
  core-data:
EOF
ok "Generated $COMPOSE_FILE (host port ${SEARXNG_PORT} -> container 8080)."

# ---------------------------
# 4. FIREWALL: RESTRICT PORT 8888 TO LOCALHOST, LAN & LOCAL DOCKER
# ---------------------------
if command -v ufw >/dev/null 2>&1; then
    sudo ufw allow from "$LAN_SUBNET" to any port "$SEARXNG_PORT" proto tcp comment 'SearXNG TCP (LAN)' \
        || warn "Could not add SearXNG UFW rule."

    AFTER_RULES="/etc/ufw/after.rules"
    if [[ -f "$AFTER_RULES" ]]; then
        BACKUP_FILE="${AFTER_RULES}.bak.$(date +%Y%m%d_%H%M%S)"
        sudo cp "$AFTER_RULES" "$BACKUP_FILE"

        if sudo python3 - "$AFTER_RULES" "$SEARXNG_PORT" "$LAN_SUBNET" <<'PYEOF'
import re
import sys

path, port, subnet = sys.argv[1], sys.argv[2], sys.argv[3]
start = "# BEGIN SEARXNG LAN-ONLY"
end = "# END SEARXNG LAN-ONLY"

with open(path, "r", encoding="utf-8") as f:
    content = f.read()

pattern = re.compile(rf"\n?{re.escape(start)}.*?{re.escape(end)}\n?", re.DOTALL)
content = pattern.sub("\n", content)

block = f"""
{start}
*filter
:DOCKER-USER - [0:0]
-A DOCKER-USER -m conntrack --ctstate RELATED,ESTABLISHED -j RETURN
-A DOCKER-USER -p tcp -m conntrack --ctorigdstport {port} --ctdir ORIGINAL -s 127.0.0.0/8 -j RETURN
-A DOCKER-USER -p tcp -m conntrack --ctorigdstport {port} --ctdir ORIGINAL -s {subnet} -j RETURN
-A DOCKER-USER -p tcp -m conntrack --ctorigdstport {port} --ctdir ORIGINAL -s 172.16.0.0/12 -j RETURN
-A DOCKER-USER -p tcp -m conntrack --ctorigdstport {port} --ctdir ORIGINAL -j DROP
COMMIT
{end}
"""

with open(path, "w", encoding="utf-8") as f:
    f.write(content.rstrip() + "\n" + block)
PYEOF
        then
            if sudo ufw status 2>/dev/null | grep -q "Status: active"; then
                if sudo ufw reload; then
                    ok "Firewall configured: port ${SEARXNG_PORT} restricted to localhost, ${LAN_SUBNET}, and local Docker."
                else
                    warn "ufw reload failed; restoring $BACKUP_FILE."
                    sudo cp "$BACKUP_FILE" "$AFTER_RULES"
                    sudo ufw reload || true
                    exit 1
                fi
            else
                ok "Rules written to $AFTER_RULES (will apply when UFW is enabled)."
            fi
        else
            err "Failed to update $AFTER_RULES."
            sudo cp "$BACKUP_FILE" "$AFTER_RULES"
            exit 1
        fi
    else
        warn "$AFTER_RULES not found; configure DOCKER-USER rules manually."
    fi
else
    warn "ufw is not installed; port ${SEARXNG_PORT} will be exposed on all interfaces."
fi

# ---------------------------
# 5. START CONTAINER & VERIFY JSON API
# ---------------------------
info "Pulling image and starting SearXNG..."
"${DOCKER_CMD[@]}" compose -f "$COMPOSE_FILE" pull || { err "docker compose pull failed."; exit 1; }
"${DOCKER_CMD[@]}" compose -f "$COMPOSE_FILE" up -d || { err "docker compose up -d failed."; exit 1; }

info "Waiting for SearXNG on http://127.0.0.1:${SEARXNG_PORT} ..."
READY=false
for _ in $(seq 1 30); do
    if curl -fsS -o /dev/null "http://127.0.0.1:${SEARXNG_PORT}/"; then
        READY=true
        break
    fi
    sleep 1
done

if [[ "$READY" != true ]]; then
    err "SearXNG did not respond within 30s. Check: ${DOCKER_CMD[*]} logs searxng"
    exit 1
fi

info "Verifying JSON search endpoint..."
JSON_RESP="$(curl -fsS "http://127.0.0.1:${SEARXNG_PORT}/search?q=linux&format=json" || true)"
if printf "%s" "$JSON_RESP" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert "results" in d' >/dev/null 2>&1; then
    ok "JSON API is operational."
else
    err "/search?format=json did not return valid JSON. Check: ${DOCKER_CMD[*]} logs searxng"
    exit 1
fi

printf "\n"
ok "Local SearXNG is ready:"
printf "  - Local:  http://localhost:%s\n" "$SEARXNG_PORT"
printf "  - LAN:    http://192.168.100.99:%s\n" "$SEARXNG_PORT"
printf "  - JSON:   http://localhost:%s/search?q=your+query&format=json\n" "$SEARXNG_PORT"
printf "  - Stats:  http://localhost:%s/stats  (active / suspended engines)\n" "$SEARXNG_PORT"
printf "  - Config: %s (owned by uid 977 after startup; edit with sudo nano)\n" "$SETTINGS_FILE"
printf "  - Update: after 'update-all', apply new image with: cd %s && docker compose up -d\n" "$SEARXNG_DIR"