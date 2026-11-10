#!/bin/sh
# Example:
# PREFIX=mgm ENDPOINT=vpn.example.com:51820 \
# SERVER_PUBLIC_KEY=... ADDRESS=10.8.0.2/32 ./wg-gen.sh

set -eu

: "${WG_DIR:=/etc/wireguard}"
: "${DNS:=1.1.1.1}"

ask() {
    eval "v=\${$1-}"
    if [ -z "$v" ]; then
        printf '%s: ' "$2" >&2
        IFS= read -r v
        [ -n "$v" ] || exit 1
        export "$1=$v"
    fi
}

ask PREFIX "prefix (3 letters)"
ask ENDPOINT "server:port"
ask SERVER_PUBLIC_KEY "server public key"
ask ADDRESS "client address"

case "$PREFIX" in
    [A-Za-z][A-Za-z][A-Za-z]) ;;
    *) echo "prefix must be exactly 3 letters" >&2; exit 1 ;;
esac

PREFIX=$(printf '%s' "$PREFIX" | tr '[:upper:]' '[:lower:]')
NAME="$PREFIX-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ' | cut -c1-6)"
BASE="${WG_DIR%/}/$NAME"
CONF="$BASE.conf"

sudo install -d -m 700 "$WG_DIR"

sudo sh -c "umask 077
wg genkey > '$BASE.private.key'
wg pubkey < '$BASE.private.key' > '$BASE.public.key'
cat > '$CONF' <<EOF
[Interface]
PrivateKey = \$(cat '$BASE.private.key')
Address = $ADDRESS
DNS = $DNS

[Peer]
PublicKey = $SERVER_PUBLIC_KEY
Endpoint = $ENDPOINT
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF"

PUBLIC_KEY=$(sudo cat "$BASE.public.key")

cat <<EOF
Created: $CONF
Client public key: $PUBLIC_KEY

Server peer:
[Peer]
PublicKey = $PUBLIC_KEY
AllowedIPs = $ADDRESS

Import with:
sudo nmcli connection import type wireguard file '$CONF'
sudo nmcli connection modify '$NAME' connection.id '$NAME' connection.interface-name '$NAME' connection.autoconnect yes
sudo nmcli connection up '$NAME'
EOF
