# RHEL FIPS + STIG standard build

Kickstarts and SOPs for building air-gapped RHEL 7, 8, 9 and 10 servers with
FIPS 140 mode enabled at install, the DISA STIG applied by the OpenSCAP
installer add-on, a LUKS-encrypted NVMe system disk, and DHCP networking.

## Layout

| Path | Purpose |
|------|---------|
| `kickstarts/rhelN-fips-stig-ks.cfg` | One editable kickstart per release. Edit every `CHANGE_ME` value. |
| `web/index.html` | Kickstart builder page: pick a release, fill in values, copy or download `ks.cfg`. Optional Tang auto-unlock. Runs in the browser and sends nothing anywhere. |
| `scripts/setup-ks-server.sh` | Sets up Apache on a lab host and serves the builder page at `/ks/`. Works on RHEL 7 (yum) and 8+ (dnf). |
| `scripts/secure-ks-server.sh` | Adds a user name and password to the builder page and limits published kickstarts to the lab network. |
| `scripts/setup-tang-server.sh` | Sets up a Tang key server (RHEL 7, 8, 9) so encrypted machines unlock at boot without typing. Handles the port, SELinux and firewall and prints the key thumbprint. |
| `scripts/publish-ks.sh` | Validates a finished kickstart and publishes it to `/ks/published/`. |
| `scripts/sanitize-ks.sh` | Makes a safe copy of a working kickstart with every secret replaced by its placeholder. |
| `scripts/push-to-github.sh` | Scans for real passwords, commits and pushes. |
| `docs/RHEL_FIPS_STIG_Build_SOP.docx` | The standard build procedure. |
| `docs/RHEL_Kickstart_Home_Lab_Steps.docx` | How to test a kickstart in a lab VM first. |
| `docs/RHEL7_FIPS_Boot_Recovery.docx` | Recovery for a system broken by editing FIPS after install. |
| `docs/PROVISIONING_STEPS.md` | **Start here.** Short steps and diagrams for provisioning RHEL 7, 8, 9 or 10 with the builder. |
| `docs/LAB_TEST_NOTES.md` | What was built and tested in the lab, and the problems hit. |
| `docs/PUSH_TO_GITHUB.md` | Step-by-step push guide. |
| `examples/` | Sanitized example kickstarts (placeholders only). |

## Rules

- Boot the installer with `fips=1`. The kickstart aborts if it is missing.
- Never toggle FIPS after install. Rebuild instead.
- Never commit real passwords, hashes or LUKS passphrases. Keep your filled-in copy as `ks.cfg` (ignored by git).
- Validate before use: `ksvalidator -v RHEL9 ks.cfg` (RHEL7, RHEL8, RHEL9 or RHEL10). RHEL 7's pykickstart cannot check RHEL 8+ files.

## Quick start (home lab)

```
sudo bash scripts/setup-ks-server.sh            # web server + builder page
sudo bash scripts/secure-ks-server.sh <user>    # login for the page
# open http://<host>/ks/ , fill in the form, copy the result into ~/ks.cfg
sudo bash scripts/publish-ks.sh ~/ks.cfg
# boot the installer with:  fips=1 inst.ks=http://<host>/ks/published/ks.cfg
sudo rm /var/www/html/ks/published/ks.cfg ~/ks.cfg     # delete after the build
```

Three different secrets are involved. Do not mix them up:

| Where it is asked | What to enter |
|---|---|
| GRUB menu, when you press `e` (user `root`) | GRUB password |
| "Please enter passphrase for disk..." at boot | LUKS passphrase (the `--passphrase=` value) |
| `login:` prompt | Admin or root password |

## Skipping the disk passphrase at boot (Tang)

The LUKS prompt (`Please enter passphrase for disk...`) appears at every boot. Removing the GRUB
password does not change it. To unlock without typing, bind the disk to a Tang server:

```
sudo bash scripts/setup-tang-server.sh 7500 <allowed-subnet>   # on the Tang server; prints the thumbprint
# builder page: tick "Auto-unlock with a Tang server", enter URL + thumbprint, build as usual
```

The passphrase stays as a fallback. The Tang server must be reachable at install time and at every boot.
Back up `/var/db/tang` on the server. Details: SOP section 9.

## Lessons from the first lab build (RHEL 9, VMware Workstation)

| Symptom | Cause and fix |
|---|---|
| Installer shows the language screen | The boot line was not applied. Re-add `fips=1 inst.ks=...` on the `linuxefi` line. Check the spelling: `inst.ks`. |
| `curl: (7) Couldn't connect` repeating | VM adapter disconnected or on another network. In VMware tick **Connected** and **Connect at power on** and use the same network as the server. |
| `curl: (22) ... error: 404` | Wrong path or file not published. URL is `/ks/published/ks.cfg`. |
| `403 Forbidden` | The VM's subnet is not in the `Require ip` line of `/etc/httpd/conf.d/ks-auth.conf`. |
| `GRUB2 encrypted password must be in grub.pbkdf2 format` | The GRUB field held a plain word. It must start with `grub.pbkdf2.sha512.` |
| `new lv is too large to fit in free space` | Disk smaller than the layout (about 85 GiB). Use a bigger disk or the builder's **Small lab disk** preset. |
| `Failed to start Cryptography Setup` at first boot | The disk passphrase was wrong or not typed in time. Click inside the VM first and type the LUKS passphrase. |
| `Authentication error` at a GRUB prompt | That prompt is the GRUB login (user `root`), not the Linux login. Press Esc and boot normally. |
| Disk passphrase prompt at every boot | That is LUKS, not GRUB. Type the passphrase, or bind to Tang (section above). |
| `tangd.socket ... Permission denied` | SELinux blocks the port. `scripts/setup-tang-server.sh` labels it or adds a local module. Keep SELinux enforcing. |
| `sudo` keeps rejecting the password | Stop after 2 tries. The STIG locks accounts after 3 failures. Reset as root: `passwd infra-user` and `faillock --user infra-user --reset`. |

## Status

Syntax-validated with pykickstart (including the Tang variants). RHEL 9.9 built end to end in a lab VM, and Tang auto-unlock confirmed working on it with a RHEL 7 Tang server. RHEL 7, 8 and 10 still need a lab build each.
