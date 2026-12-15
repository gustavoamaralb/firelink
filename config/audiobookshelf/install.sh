#!/bin/sh
# Instala o Audiobookshelf (servidor de audiolivros) no firelink.
# Uso: sudo sh install.sh   (porta 13378; o nftables já só aceita conexões novas da rede de casa)
set -eu
[ "$(id -u)" -eq 0 ] || { echo "rode com sudo"; exit 1; }

PASTA=/srv/firelink/bau/audioteca
DONO=${SUDO_USER:-root}   # quem rodou o sudo fica dono da pasta

# 1. repositório oficial, com a chave restrita a ele (signed-by)
apt-get install -y gnupg curl
install -d -m 755 /etc/apt/keyrings
curl -fsSL https://advplyr.github.io/audiobookshelf-ppa/KEY.gpg \
  | gpg --dearmor --yes -o /etc/apt/keyrings/audiobookshelf.gpg
chmod 644 /etc/apt/keyrings/audiobookshelf.gpg
echo "deb [signed-by=/etc/apt/keyrings/audiobookshelf.gpg] https://advplyr.github.io/audiobookshelf-ppa ./" \
  > /etc/apt/sources.list.d/audiobookshelf.list
apt-get update
apt-get install -y audiobookshelf

# 2. usuário com que o serviço roda (o pacote cria; descobre em vez de supor)
U=$(systemctl show -p User --value audiobookshelf.service)
[ -n "$U" ] || U=root
echo "serviço roda como: $U"

# 3. pasta da biblioteca no baú, no mesmo molde da ebiblioteca:
#    dono = quem rodou o sudo, grupo bau com setgid, família escreve, servidor só lê
install -d -o "$DONO" -g bau -m 2770 "$PASTA"
setfacl -m g:bau:rwx -m d:g:bau:rwx -m d:u::rwx -m d:g::rwx -m d:o::--- "$PASTA"
if [ "$U" != root ]; then
  setfacl -m u:"$U":--x /srv/firelink/bau
  setfacl -m u:"$U":r-x -m d:u:"$U":r-x "$PASTA"
fi

systemctl enable --now audiobookshelf.service
sleep 5
systemctl --no-pager --lines=0 status audiobookshelf.service || true
echo
echo "Pronto: http://firelink.local:13378  (crie a conta de administrador no primeiro acesso)"
echo "Biblioteca: $PASTA  (um livro por pasta)"
