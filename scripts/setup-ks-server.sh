#!/bin/bash
# Set up a small kickstart web server on a RHEL 7/8/9/10 (or Rocky/Alma/Fedora) lab host.
# Serves the kickstart builder page and the template kickstarts at http://<host>/ks/
# Run as root from inside the repo:  sudo ./scripts/setup-ks-server.sh
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run as root (sudo)." >&2; exit 1; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEBROOT=/var/www/html/ks

# RHEL 7 has yum only; RHEL 8 and newer have dnf.
if command -v dnf >/dev/null 2>&1; then PM=dnf; else PM=yum; fi
"$PM" install -y httpd pykickstart

mkdir -p "$WEBROOT/published"
install -m 0644 "$REPO/web/index.html" "$WEBROOT/index.html"
install -m 0644 "$REPO"/kickstarts/*.cfg "$WEBROOT/"

systemctl enable --now httpd

if systemctl is-active --quiet firewalld; then
  firewall-cmd --permanent --add-service=http
  # libvirt NAT network, if present
  firewall-cmd --permanent --zone=libvirt --add-service=http 2>/dev/null || true
  firewall-cmd --reload
fi

restorecon -R /var/www/html 2>/dev/null || true

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
echo
echo "Kickstart server is up."
echo "  Builder page : http://${IP:-<this-host>}/ks/"
echo "  Add a login now:  sudo bash scripts/secure-ks-server.sh <username>"
echo "  Publish a kickstart with:  sudo bash scripts/publish-ks.sh /path/to/ks.cfg [name]"
