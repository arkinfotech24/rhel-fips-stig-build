# RHEL FIPS + STIG standard build

Kickstarts and SOPs for building air-gapped RHEL 7, 8, 9 and 10 servers with
FIPS 140 mode enabled at install, the DISA STIG applied by the OpenSCAP
installer add-on, a LUKS-encrypted NVMe system disk, and DHCP networking.

## Layout

| Path | Purpose |
|------|---------|
| `kickstarts/rhelN-fips-stig-ks.cfg` | One editable kickstart per release. Edit every `CHANGE_ME` value. |
| `web/index.html` | Kickstart builder page: pick a release, fill in values, copy or download `ks.cfg`. Runs in the browser, sends nothing anywhere. |
| `scripts/setup-ks-server.sh` | Sets up Apache on a lab host and serves the builder page and template kickstarts at `/ks/`. |
| `scripts/secure-ks-server.sh` | Adds a user name and password to the web server, and limits published kickstarts to the lab network. |
| `scripts/publish-ks.sh` | Validates a finished kickstart and publishes it for the installer to fetch. |
| `docs/RHEL_FIPS_STIG_Build_SOP.docx` | The standard build procedure. |
| `docs/RHEL_Kickstart_Home_Lab_Steps.docx` | How to test a kickstart in a lab VM first. |
| `docs/RHEL7_FIPS_Boot_Recovery.docx` | Recovery steps for a system broken by editing FIPS after install. |

## Rules

- Boot the installer with `fips=1`. The kickstart aborts if it is missing.
- Never toggle FIPS after install. Rebuild instead.
- Never commit real passwords, hashes or LUKS passphrases. Keep your filled-in copy as `ks.cfg` (ignored by git).
- Validate before use: `ksvalidator -v RHEL9 ks.cfg` (RHEL7, RHEL8, RHEL9 or RHEL10).

## Status

Syntax-validated with pykickstart. Not yet test-installed on hardware: run one lab build per release.

## Quick start (home lab)

```
sudo bash scripts/setup-ks-server.sh          # web server + builder page
sudo bash scripts/secure-ks-server.sh <user>  # login for the page; installer URL limited to the lab network
# open http://<host>/ks/ , fill in the form, download ks.cfg
sudo bash scripts/publish-ks.sh ~/Downloads/ks.cfg
# boot the installer with:  fips=1 inst.ks=http://<host>/ks/published/ks.cfg
sudo rm /var/www/html/ks/published/ks.cfg                # delete it after the build
```
