#!/bin/bash
# Put a login on the kickstart web server.
#   /ks/            builder page and templates -> user name + password
#   /ks/published/  finished kickstarts        -> lab network only (the installer cannot type a password)
# Usage: sudo bash scripts/secure-ks-server.sh <username> [lab-subnet ...]
# Example: sudo bash scripts/secure-ks-server.sh infra-user 192.168.1.0/24
# With no subnet given, the host's own /24 is used. The libvirt VM network (192.168.122.0/24) is always allowed.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run as root (sudo)." >&2; exit 1; }
USER_NAME="${1:?usage: secure-ks-server.sh <username> [lab-subnet ...]}"
shift || true

NETS=("$@")
if [ "${#NETS[@]}" -eq 0 ]; then
  IP="$(hostname -I | awk '{print $1}')"
  [ -n "$IP" ] || { echo "Could not detect this host's IP; pass the subnet, e.g. 192.168.1.0/24" >&2; exit 1; }
  NETS=("${IP%.*}.0/24")
fi
NETS+=("192.168.122.0/24")

if command -v dnf >/dev/null 2>&1; then PM=dnf; else PM=yum; fi
"$PM" install -y httpd-tools

HT=/etc/httpd/.ks-htpasswd
if [ -f "$HT" ]; then
  htpasswd -B "$HT" "$USER_NAME"          # add or change this user
else
  htpasswd -B -c "$HT" "$USER_NAME"       # first user: creates the file
fi
chown root:apache "$HT"
chmod 0640 "$HT"
restorecon "$HT" 2>/dev/null || true

mkdir -p /var/www/html/ks/published

cat > /etc/httpd/conf.d/ks-auth.conf << CONF
# Managed by secure-ks-server.sh
<Directory "/var/www/html/ks">
    Options -Indexes
    AuthType Basic
    AuthName "Kickstart server"
    AuthUserFile $HT
    Require valid-user
</Directory>

# The installer fetches the kickstart without a login, so limit this folder to the lab network.
<Directory "/var/www/html/ks/published">
    Options -Indexes
    Require ip ${NETS[*]}
</Directory>
CONF

httpd -t
systemctl reload httpd

IPA="$(hostname -I | awk '{print $1}')"
echo
echo "Done. Test it:"
echo "  curl -I http://localhost/ks/                        # expect 401"
echo "  curl -I -u $USER_NAME http://localhost/ks/          # expect 200 after the password prompt"
echo "  Allowed networks for /ks/published/: ${NETS[*]}"
echo "  Installer URL: http://${IPA:-<this-host>}/ks/published/ks.cfg"
