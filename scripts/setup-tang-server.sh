#!/bin/bash
# Set up a Tang server so LUKS-encrypted RHEL machines can unlock themselves at boot.
# Works on RHEL 7, 8 and 9 (yum or dnf). Run as root on the machine that will hold the keys.
#
#   sudo bash setup-tang-server.sh [PORT] [ALLOWED_SUBNET]
#   sudo bash setup-tang-server.sh 7500 172.25.250.0/24
#
# PORT defaults to 7500 (port 80 is usually taken by Apache). If ALLOWED_SUBNET is
# given, only that network can reach Tang; otherwise the port is opened to everyone
# the firewall zone allows.
set -eu

PORT="${1:-7500}"
SUBNET="${2:-}"
DROPIN="${TANG_DROPIN_DIR:-/etc/systemd/system/tangd.socket.d}"

[ "$(id -u)" -eq 0 ] || { echo "Run as root (sudo)." >&2; exit 1; }
case "$PORT" in ''|*[!0-9]*) echo "PORT must be a number." >&2; exit 1 ;; esac
[ "$PORT" -ge 1 ] && [ "$PORT" -le 65535 ] || { echo "PORT must be 1-65535." >&2; exit 1; }
if [ -n "$SUBNET" ]; then
  case "$SUBNET" in *[!0-9./]*) echo "ALLOWED_SUBNET must look like 192.168.1.0/24." >&2; exit 1 ;; esac
fi
PM="$(command -v dnf || command -v yum)" || { echo "Neither dnf nor yum found." >&2; exit 1; }

echo "== 1/5 Installing tang"
$PM install -y tang
# SELinux tools: the package name differs between RHEL 7 and RHEL 8+
$PM install -y policycoreutils-python-utils 2>/dev/null || $PM install -y policycoreutils-python || true

echo "== 2/5 Listening on port $PORT"
mkdir -p "$DROPIN"
printf '[Socket]\nListenStream=\nListenStream=%s\n' "$PORT" > "$DROPIN/port.conf"
systemctl daemon-reload

echo "== 3/5 SELinux"
if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce)" != "Disabled" ] && command -v semanage >/dev/null 2>&1; then
  if semanage port -l | grep -q '^tangd_port_t'; then
    if semanage port -l | grep '^tangd_port_t' | grep -qw "$PORT"; then
      echo "Port $PORT already labelled tangd_port_t."
    else
      semanage port -a -t tangd_port_t -p tcp "$PORT" || semanage port -m -t tangd_port_t -p tcp "$PORT"
      echo "Labelled port $PORT as tangd_port_t."
    fi
  else
    echo "This policy has no tangd_port_t. Will add a local module only if SELinux blocks the port."
  fi
fi

echo "== 4/5 Starting tangd.socket"
if ! systemctl enable --now tangd.socket; then
  if command -v audit2allow >/dev/null 2>&1 && command -v ausearch >/dev/null 2>&1 \
     && ausearch -m avc --raw -ts recent 2>/dev/null | grep "src=$PORT" | grep -q name_bind; then
    echo "SELinux blocked the bind. Installing a small local policy module (tangd$PORT)."
    WORK="$(mktemp -d)"
    ( cd "$WORK" \
      && ausearch -m avc --raw -ts recent | grep "src=$PORT" | audit2allow -M "tangd$PORT" >/dev/null \
      && cat "tangd$PORT.te" \
      && semodule -i "tangd$PORT.pp" )
    rm -rf "$WORK"
    systemctl reset-failed tangd.socket 2>/dev/null || true
    systemctl enable --now tangd.socket
  else
    echo "tangd.socket failed to start. Check: systemctl status tangd.socket ; journalctl -u tangd.socket" >&2
    exit 1
  fi
fi

echo "== 5/5 Firewall"
if systemctl is-active --quiet firewalld 2>/dev/null; then
  if [ -n "$SUBNET" ]; then
    firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=$SUBNET port port=$PORT protocol=tcp accept"
  else
    firewall-cmd --permanent --add-port="$PORT/tcp"
  fi
  firewall-cmd --reload
else
  echo "firewalld is not running; nothing to open."
fi

echo
if curl -fsS "http://localhost:$PORT/adv" >/dev/null; then
  echo "Tang is answering on port $PORT."
else
  echo "Tang did not answer on localhost:$PORT. Check: systemctl status tangd.socket" >&2
  exit 1
fi
echo
echo "Key thumbprint (paste this into the kickstart builder, or use it with clevis luks bind):"
tang-show-keys "$PORT"
echo
echo "Tang URL for clients: http://$(hostname -I 2>/dev/null | awk '{print $1}'):$PORT"
echo
echo "Back up /var/db/tang. Anyone holding those keys can unlock every machine bound to this server."
