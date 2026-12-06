#!/usr/bin/env bash
# Make <host>-secrets.tar.gpg for the installer of a host (installer/module.nix).
# Run as root on a cluster host that has /persist/secrets.
#
# Usage: pack-secrets.sh <host> <host-only-dir> <wifi-ssid> <output-file> [wifi-address]
#
# <host-only-dir> holds the files that only the new host has, in their final
# layout:
#   persist/etc/ssh/ssh_host_ed25519_key{,.pub}
#   persist/secrets/agentic-writing/wg.key
#   persist/secrets/proton.key, persist/secrets/proton-sc.key
#   home/schrodingerzy/.config/Yubico/u2f_keys   (optional; made with
#     pamu2fcfg -o pam://<host> -i pam://<host>)
# [wifi-address] is the hardware address that the Wi-Fi profile uses. Give it
# for a host whose Wi-Fi chip has no address of its own under Linux; such a
# chip gets a new random address at each start.
# The passphrase you type here is the ZFS passphrase of the host: the installer
# asks for it once and uses it for both.
set -euo pipefail

host=$1
host_only=$2
ssid=$3
output=$4
wifi_address=${5:-}
secrets=/persist/secrets
repo=/persist/etc/nixos
user=schrodingerzy

[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 1; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/persist/secrets" "$stage/persist/etc/NetworkManager/system-connections"

# Secrets shared by every host.
(
  cd "$secrets"
  cp -a --parents \
    root.hash "$user.hash" guest.hash \
    hosts nut-remote.pass restic-password nix-cache-key.pem vpn-sc-domains.conf \
    sccache/aws-credentials \
    agentic-writing/cluster.token agentic-writing/hf.token \
    "$stage/persist/secrets/"
)
# rclone keeps session tokens in its config; the host must do its own login.
grep -v '^client_' "$secrets/rclone.conf" > "$stage/persist/secrets/rclone.conf"
chmod 600 "$stage/persist/secrets/rclone.conf"

# Wi-Fi profile, without the bindings to this host's adapter.
profile=$(grep -l "^ssid=$ssid\$" /persist/etc/NetworkManager/system-connections/*.nmconnection | head -n 1)
[ -n "$profile" ] || { echo "No Wi-Fi profile for $ssid."; exit 1; }
staged_profile="$stage/persist/etc/NetworkManager/system-connections/$ssid.nmconnection"
grep -vE '^(uuid|interface-name|mac-address|cloned-mac-address|timestamp)=' "$profile" > "$staged_profile"
if [ -n "$wifi_address" ]; then
  sed -i "/^\\[wifi\\]\$/a cloned-mac-address=$wifi_address" "$staged_profile"
fi
chmod 600 "$staged_profile"

# The files that only the new host has.
cp -a "$host_only/persist/." "$stage/persist/"
chown -R root:root "$stage/persist"
# The directory modes must not come from the host-only directory: the
# installed system gives /etc the mode of /persist/etc.
find "$stage/persist" -type d -exec chmod 755 {} +
chmod 700 "$stage/persist/etc/ssh" "$stage/persist/secrets/agentic-writing"

# The config repository, with its history.
git -C "$repo" bundle create --quiet "$stage/persist/etc/nixos.bundle" --all
git -C "$repo" remote get-url origin > "$stage/persist/etc/nixos.origin"

# Files for the home dataset (the security key registration for sudo).
if [ -d "$host_only/home" ]; then
  cp -a "$host_only/home" "$stage/home"
  chown root:root "$stage/home"
  chown -R "$(id -u "$user"):$(id -g "$user")" "$stage/home/$user"
  chmod 700 "$stage/home/$user"
fi

while true; do
  passphrase=$(systemd-ask-password --timeout=0 "ZFS passphrase for $host:")
  again=$(systemd-ask-password --timeout=0 "Type it again:")
  [ "$passphrase" = "$again" ] && [ -n "$passphrase" ] && break
  echo "The two entries differ. Try again."
done

rm -f "$output"
tar --create --numeric-owner --directory "$stage" persist $([ -d "$stage/home" ] && echo home) \
  | gpg --batch --quiet --pinentry-mode loopback --passphrase-fd 3 \
    --symmetric --cipher-algo AES256 --no-symkey-cache --output "$output" 3<<<"$passphrase"
# The file is encrypted; let the calling user copy it to the stick.
chown "${SUDO_UID:-0}" "$output"
echo "Wrote $output"
