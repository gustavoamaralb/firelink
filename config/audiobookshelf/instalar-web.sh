#!/bin/sh
# Firelink theme and Audioteca icons in Audiobookshelf.
#   sudo sh instalar-web.sh
# Audiobookshelf's web client is inside its binary, so nothing of it is changed:
# it moves to 127.0.0.1:13379 (systemd drop-in) and Caddy answers on :13378,
# adding the theme to the page and passing everything else through (API,
# websockets, audio, phone apps). Safe to run again. If anything fails, the
# previous setup is put back. Undo: sudo sh instalar-web.sh --remover
set -eu
[ "$(id -u)" = 0 ] || { echo "rode com sudo"; exit 1; }
AQUI=$(cd "$(dirname "$0")" && pwd)
F=/usr/local/share/firelink/audiobookshelf
D=/etc/systemd/system/audiobookshelf.service.d
C=/etc/caddy/Caddyfile
BLOCO='^# audiobookshelf: Firelink theme'

sem_bloco() { awk -v b="$BLOCO" '$0 ~ b {fora=1} !fora {print} fora && /^}/ {fora=0}' "$1"; }
desfazer() {
    sem_bloco "$C" > "$C.novo" && cat "$C.novo" > "$C"; rm -f "$C.novo"
    rm -rf "$D/firelink-web.conf" "$F" /usr/local/sbin/audiobookshelf-firelink-web
    systemctl daemon-reload
    systemctl restart caddy; systemctl restart audiobookshelf
}
if [ "${1:-}" = "--remover" ]; then desfazer; echo "tema removido; Audiobookshelf de volta à porta 13378"; exit 0; fi

[ -f "$AQUI/firelink.css" ] || { echo "rode build.sh antes"; exit 1; }
install -d "$F/web"
install -m 644 "$AQUI/firelink.css" "$AQUI"/icons/* "$F/web/"
install -m 755 "$AQUI/audiobookshelf-firelink-web" /usr/local/sbin/audiobookshelf-firelink-web

# Caddyfile: swap our block, validate before touching the real file
N=$(mktemp -d)
trap 'rm -rf "$N"' EXIT
sem_bloco "$C" > "$N/Caddyfile"; cat "$AQUI/audiobookshelf.caddy" >> "$N/Caddyfile"
caddy validate --config "$N/Caddyfile" --adapter caddyfile >"$N/log" 2>&1 || { cat "$N/log"; echo "Caddyfile inválido; nada foi mudado"; exit 1; }
cp -p "$C" "$C.antes-audioteca"

# a later EnvironmentFile wins over /etc/default/audiobookshelf, which stays as the package left it
printf 'HOST=127.0.0.1\nPORT=13379\n' > "$F/porta.env"
mkdir -p "$D"
printf '[Service]\nTimeoutStartSec=240\nEnvironmentFile=%s/porta.env\nExecStartPost=-+/usr/local/sbin/audiobookshelf-firelink-web\n' "$F" > "$D/firelink-web.conf"
systemctl daemon-reload
systemctl restart audiobookshelf || true
cat "$N/Caddyfile" > "$C"
systemctl restart caddy || true      # "admin off" in the Caddyfile: reload is not available
sleep 2

if curl -fs -m 10 http://127.0.0.1:13378/healthcheck >/dev/null &&
   curl -fs -m 10 -H 'Accept: text/html' http://127.0.0.1:13378/audiobookshelf/ | grep -q firelink.css &&
   curl -fs -m 10 http://127.0.0.1/ >/dev/null; then
    echo "Audiobookshelf: tema Firelink e ícones da Audioteca aplicados"
else
    echo "algo não respondeu; voltando ao que era"; desfazer; exit 1
fi
