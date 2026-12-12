#!/bin/bash
# Check the repo for real passwords, commit, and push to GitHub.
# Works with old Git (RHEL 7, Git 1.8) as well as new.
#
# Usage:  bash scripts/push-to-github.sh <github-user> <repo-name> ["commit message"]
# Example: bash scripts/push-to-github.sh arkinfotech24 rhel-fips-stig-build
#
# Create the EMPTY repository on github.com first. When Git asks for a password,
# paste a personal access token (GitHub no longer accepts account passwords).
set -euo pipefail

GH_USER="${1:?usage: push-to-github.sh <github-user> <repo-name> [message]}"
REPO="${2:?usage: push-to-github.sh <github-user> <repo-name> [message]}"
MSG="${3:-Update kickstarts, builder page and docs}"
URL="${REMOTE_URL:-https://github.com/$GH_USER/$REPO.git}"

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# ---- 1. Secret check: stop before anything is committed ----
fail=0
echo "Checking for real passwords..."

hits="$(grep -rElI '\$6\$[A-Za-z0-9./]{8,16}\$[A-Za-z0-9./]{40,}' . --exclude-dir=.git || true)"
[ -n "$hits" ] && { echo "REAL PASSWORD HASH (SHA-512) found in:"; echo "$hits"; fail=1; }

hits="$(grep -rElI 'grub\.pbkdf2\.sha512\.[0-9]+\.[0-9A-Fa-f]{40,}' . --exclude-dir=.git || true)"
[ -n "$hits" ] && { echo "REAL GRUB HASH found in:"; echo "$hits"; fail=1; }

hits="$(grep -rHn --include='*.cfg' --exclude-dir=.git -e '--passphrase=' . | grep -v 'CHANGE_ME' | cut -d: -f1,2 || true)"
[ -n "$hits" ] && { echo "REAL LUKS PASSPHRASE found at (file:line):"; echo "$hits"; fail=1; }

hits="$(grep -rHnE --include='*.cfg' --exclude-dir=.git 'printf .%s. .*\| clevis luks bind' . | grep -v 'CHANGE_ME' | cut -d: -f1,2 || true)"
[ -n "$hits" ] && { echo "REAL LUKS PASSPHRASE (Tang bind line) found at (file:line):"; echo "$hits"; fail=1; }

hits="$(find . -name 'ks.cfg' -not -path './.git/*' || true)"
[ -n "$hits" ] && { echo "A filled-in ks.cfg is inside the repo folder:"; echo "$hits"; fail=1; }

if [ "$fail" -ne 0 ]; then
  echo
  echo "STOPPED. Remove or sanitize those files (see scripts/sanitize-ks.sh), then run this again."
  exit 1
fi
echo "OK: no real passwords found."

# ---- 2. Git setup ----
if [ ! -d .git ]; then
  git init
  git symbolic-ref HEAD refs/heads/main     # same result as 'git init -b main', works on old Git
fi

if [ -z "$(git config user.name || true)" ] || [ -z "$(git config user.email || true)" ]; then
  echo "Git does not know who you are. Run these once, then try again:" >&2
  echo "  git config --global user.name  \"Your Name\"" >&2
  echo "  git config --global user.email \"you@example.com\"" >&2
  exit 1
fi

if git remote | grep -qx origin; then git remote set-url origin "$URL"; else git remote add origin "$URL"; fi

# ---- 3. Commit ----
git add -A
echo
git status --short
if git diff --cached --quiet; then
  echo "Nothing new to commit."
else
  git commit -m "$MSG"
fi

# ---- 4. Push ----
echo
echo "Pushing to $URL"
echo "(When asked: user name = $GH_USER, password = your personal access token)"
git push -u origin HEAD:main
echo
echo "Done: https://github.com/$GH_USER/$REPO"
