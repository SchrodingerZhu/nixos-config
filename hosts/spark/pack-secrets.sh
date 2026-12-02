#!/usr/bin/env bash
# Make spark-secrets.tar.gpg for the spark installer (hosts/spark/installer.nix).
# Run as root on a cluster host that has /persist/secrets.
#
# Usage: pack-secrets.sh <spark-only-dir> <wifi-ssid> <output-file>
#
# <spark-only-dir> holds the files that only spark has, in their final layout:
#   persist/etc/ssh/ssh_host_ed25519_key{,.pub}
#   persist/secrets/agentic-writing/wg.key
#   persist/secrets/proton.key, persist/secrets/proton-sc.key
#   home/schrodingerzy/.config/Yubico/u2f_keys   (optional; made with
#     pamu2fcfg -o pam://spark -i pam://spark)
# The passphrase you type here is the ZFS passphrase of spark: the installer
# asks for it once and uses it for both.
set -euo pipefail

spark_only=$1
ssid=$2
output=$3
secrets=/persist/secrets
repo=/persist/etc/nixos
user=schrodingerzy

[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 1; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/persist/secrets" "$stage/persist/etc/NetworkManager/system-connections"
chmod 700 "$stage/persist/secrets"

# Secrets shared by every host.
(
  cd "$secrets"
  cp -a --parents \
    root.hash "$user.hash" guest.hash \
    nut-remote.pass restic-password nix-cache-key.pem vpn-sc-domains.conf \
    sccache/aws-credentials \
    agentic-writing/cluster.token agentic-writing/hf.token \
    "$stage/persist/secrets/"
)
# rclone keeps session tokens in its config; spark must do its own login.
grep -v '^client_' "$secrets/rclone.conf" > "$stage/persist/secrets/rclone.conf"
chmod 600 "$stage/persist/secrets/rclone.conf"

# Wi-Fi profile, without the bindings to this host's adapter.
profile=$(grep -l "^ssid=$ssid\$" /persist/etc/NetworkManager/system-connections/*.nmconnection | head -n 1)
[ -n "$profile" ] || { echo "No Wi-Fi profile for $ssid."; exit 1; }
grep -vE '^(uuid|interface-name|mac-address|timestamp)=' "$profile" \
  > "$stage/persist/etc/NetworkManager/system-connections/$ssid.nmconnection"
chmod 600 "$stage/persist/etc/NetworkManager/system-connections/$ssid.nmconnection"

# The files that only spark has.
cp -a "$spark_only/persist/." "$stage/persist/"
chown -R root:root "$stage/persist"

# The config repository, with its history.
git -C "$repo" bundle create --quiet "$stage/persist/etc/nixos.bundle" --all
git -C "$repo" remote get-url origin > "$stage/persist/etc/nixos.origin"

# Files for the home dataset (the security key registration for sudo).
if [ -d "$spark_only/home" ]; then
  cp -a "$spark_only/home" "$stage/home"
  chown root:root "$stage/home"
  chown -R "$(id -u "$user"):$(id -g "$user")" "$stage/home/$user"
  chmod 700 "$stage/home/$user"
fi

while true; do
  passphrase=$(systemd-ask-password --timeout=0 "ZFS passphrase for spark:")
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
