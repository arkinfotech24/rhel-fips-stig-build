#!/bin/bash
# Validate a kickstart and publish it to the lab web server.
# Usage: sudo ./scripts/publish-ks.sh ks.cfg [published-name]
# The first line of the file must be #version=RHEL7|RHEL8|RHEL9|RHEL10 (the builder adds it).
set -euo pipefail

f="${1:?usage: publish-ks.sh <kickstart-file> [published-name]}"
name="${2:-ks.cfg}"
[ -r "$f" ] || { echo "Cannot read $f" >&2; exit 1; }
case "$name" in */*|"") echo "Name must be a plain file name." >&2; exit 1;; esac

ver="$(sed -n '1s/^#version=//p' "$f")"
[ -n "$ver" ] || { echo "First line must be #version=RHELn" >&2; exit 1; }

if grep -v '^[[:space:]]*#' "$f" | grep -q 'CHANGE_ME'; then
  echo "Unedited CHANGE_ME values remain:" >&2
  grep -v '^[[:space:]]*#' "$f" | grep -o 'CHANGE_ME[A-Z0-9_]*' | sort -u >&2
  exit 1
fi

# Older hosts (RHEL 7) ship a pykickstart that does not know newer releases.
if ksvalidator -l 2>/dev/null | grep -qx "$ver"; then
  ksvalidator -v "$ver" "$f"
else
  echo "WARNING: this host's pykickstart does not support $ver, so the syntax check was skipped." >&2
  echo "         Validate on a newer host:  ksvalidator -v $ver $f" >&2
fi

# Not world-readable: a finished kickstart holds a plain-text LUKS passphrase.
mkdir -p /var/www/html/ks/published
install -m 0640 -o root -g apache "$f" "/var/www/html/ks/published/$name"
restorecon "/var/www/html/ks/published/$name" 2>/dev/null || true

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
echo "Published: http://${IP:-<this-host>}/ks/published/$name"
echo "Delete it after the build:  sudo rm /var/www/html/ks/published/$name"
