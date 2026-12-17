#!/bin/sh
# firelink: Tailscale, to reach the media from outside the house (phones on mobile data).
# Over Tailscale only these are accepted: DNS (53), home page (80), Kavita (5000),
# Jellyfin (8096) and Audiobookshelf (13378). The firewall rules for that are already in
# config/nftables.conf and the Caddy filters in config/caddy/Caddyfile and
# config/audiobookshelf/audiobookshelf.caddy; this script only installs and joins.
# Usage: sudo sh install.sh            (prints a login link at the end)
#        sudo sh install.sh --remover  (leaves the tailnet and removes the package)
set -eu
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }

if [ "${1:-}" = "--remover" ]; then
  tailscale logout 2>/dev/null || true
  apt-get purge -y tailscale || true
  rm -f /etc/apt/sources.list.d/tailscale.list /usr/share/keyrings/tailscale-archive-keyring.gpg
  echo "removed."; exit 0
fi

codename=$(. /etc/os-release; echo "$VERSION_CODENAME")
curl -fsSL "https://pkgs.tailscale.com/stable/debian/$codename.noarmor.gpg" -o /usr/share/keyrings/tailscale-archive-keyring.gpg
chmod 644 /usr/share/keyrings/tailscale-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/tailscale-archive-keyring.gpg] https://pkgs.tailscale.com/stable/debian $codename main" > /etc/apt/sources.list.d/tailscale.list
apt-get update
apt-get install -y tailscale

# --netfilter-mode=off: /etc/nftables.conf starts with "flush ruleset", so the firewall
#   keeps only its own rules instead of fighting with the ones Tailscale would add.
# --accept-dns=false: the server keeps its own DNS (it *is* the DNS for the tailnet).
tailscale up --netfilter-mode=off --accept-dns=false --hostname=firelink
# unattended-upgrades only follows Debian's archives; Tailscale updates itself.
tailscale set --auto-update
tailscale ip -4
