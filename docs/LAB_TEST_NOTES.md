# Lab test notes: RHEL 9 kickstart on VMware Workstation

Test setup: kickstart server on a RHEL 7 VM (Apache, builder page, login), target VM on
VMware Workstation (UEFI, 100 GB virtual NVMe disk, DHCP). Installer ISO: RHEL 9.9 DVD,
booted from the "Install ... in FIPS mode" menu entry.

## Result

- Kickstart fetched over HTTP, `%pre` FIPS check passed, STIG add-on ran, install completed.
- First boot asked for the LUKS passphrase and unlocked the encrypted NVMe disk.
- Login banner shows the DoD notice (STIG applied).
- TODO: record the output of `fips-mode-setup --check`, `lsblk -f`, `getenforce` and the oscap totals here.

## Problems hit and fixes

| Symptom | Cause | Fix |
|---|---|---|
| Graphical language screen appears instead of an automated install | Boot line typo (`inat.ks=` instead of `inst.ks=`) | Retype the option; spell it i-n-s-t |
| `curl: (7) Couldn't connect to server` in the installer | VM network adapter not connected (`NO-CARRIER`), or on a different VMware network than the server | Tick Connected and Connect at power on; use the same network type as the server VM |
| `curl: (22) ... error: 404` | Kickstart not published, or URL missing `/ks/` | URL is `http://<host>/ks/published/ks.cfg`; run `publish-ks.sh` |
| 403 from the published folder | VM subnet not in the `Require ip` line | Add the subnet in `/etc/httpd/conf.d/ks-auth.conf`, reload Apache |
| "GRUB2 encrypted password must be in grub.pbkdf2 format" | Plain word in the GRUB hash field | Use the `grub.pbkdf2.sha512...` line from `grub2-mkpasswd-pbkdf2` |
| "new lv is too large to fit in free space" | Disk smaller than the layout (about 85 GiB) | Use a 100 GB disk or shrink the logvol sizes |
| Disk passphrase prompt fails | Typed the GRUB or login password instead of the LUKS passphrase | Use the passphrase value set on the `part pv.01` line of the kickstart |
| `sudo` rejects the password repeatedly | Wrong password; STIG faillock locks after 3 failures | Stop, check `faillock --user <name>`, reset as root with `faillock --reset` |

## Three different passwords

| Prompt | Password |
|---|---|
| GRUB menu editing (user `root`) | GRUB password |
| "Please enter passphrase for disk" | LUKS passphrase |
| `login:` and `sudo` | Account password |

## Host notes (RHEL 7 kickstart server)

- Use `yum`, not `dnf`. `git init -b` does not exist in old Git; use `git init` then
  `git symbolic-ref HEAD refs/heads/main`.
- The host's pykickstart cannot validate RHEL 8, 9 or 10 syntax; validate on a newer host.
