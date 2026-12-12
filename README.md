# RHEL FIPS + STIG standard build

Kickstarts and SOPs for building air-gapped RHEL 7, 8, 9 and 10 servers with
FIPS 140 mode enabled at install, the DISA STIG applied by the OpenSCAP
installer add-on, a LUKS-encrypted NVMe system disk, and DHCP networking.

## Layout

| Path | Purpose |
|------|---------|
| `kickstarts/rhelN-fips-stig-ks.cfg` | One editable kickstart per release. Edit every `CHANGE_ME` value. |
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
