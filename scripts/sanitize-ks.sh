#!/bin/bash
# Make a safe copy of a working kickstart: every secret becomes its CHANGE_ME placeholder.
# Usage: bash scripts/sanitize-ks.sh ~/ks.cfg examples/rhel9-lab-working-ks.cfg
set -euo pipefail
in="${1:?usage: sanitize-ks.sh <filled-in-ks> <output-file>}"
out="${2:?usage: sanitize-ks.sh <filled-in-ks> <output-file>}"
[ -r "$in" ] || { echo "Cannot read $in" >&2; exit 1; }
mkdir -p "$(dirname "$out")"

sed -E -e 's~^rootpw --iscrypted .*~rootpw --iscrypted CHANGE_ME_SHA512_ROOT_HASH~' \
    -e '/^user / s~--password=.*~--password=CHANGE_ME_SHA512_ADMIN_HASH~' \
    -e '/^bootloader/ s~--password=.*~--password=CHANGE_ME_GRUB_PBKDF2_HASH~' \
    -e 's~--passphrase=("[^"]*"|[^ ]*)~--passphrase=CHANGE_ME_TEMP_LUKS_PASSPHRASE~' \
    -e 's~^([[:space:]]*printf \x27%s\x27 ).* \| clevis luks bind~\1\x27CHANGE_ME_TEMP_LUKS_PASSPHRASE\x27 | clevis luks bind~' \
    "$in" > "$out"

echo "Wrote $out"
echo "Still review it by eye for anything specific to your network (host names, NTP and mirror servers):"
grep -nE '^(network --hostname|timezone|timesource|url|repo)' "$out" || true
