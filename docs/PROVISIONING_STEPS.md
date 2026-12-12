# Provision a RHEL server with the kickstart builder

Short version: fill in the builder page, publish the file, boot the new machine with `fips=1 inst.ks=...`, check it, delete the file.

## The big picture

```mermaid
flowchart LR
    B["1. Builder page<br/>http://SERVER/ks/"] -->|"copy result"| F["2. ~/ks.cfg<br/>on the kickstart server"]
    F -->|"publish-ks.sh"| P["3. Published file<br/>/ks/published/ks.cfg"]
    P -->|"inst.ks=URL"| N["4. New machine<br/>installer boots with fips=1"]
    N --> D["5. Installed server<br/>FIPS + STIG + encrypted disk"]
    T["Tang server<br/>(optional)"] -.->|"unlocks disk at boot"| D
```

## Which release? Pick one path

```mermaid
flowchart TD
    S["Need a new server"] --> Q{"Which RHEL?"}
    Q -->|"7.9"| R7["RHEL 7<br/>Boot menu: add fips=1 by hand<br/>Hashes: python crypt<br/>Disk: LUKS1"]
    Q -->|"8.x"| R8["RHEL 8<br/>Boot menu: add fips=1 by hand<br/>Hashes: openssl passwd -6<br/>Disk: LUKS2"]
    Q -->|"9.x"| R9["RHEL 9<br/>Menu entry: Install in FIPS mode<br/>(or add fips=1 by hand)<br/>Lab-tested"]
    Q -->|"10.x"| R10["RHEL 10<br/>Menu entry: Install in FIPS mode<br/>(or add fips=1 by hand)<br/>Check the STIG profile exists"]
    R7 --> C["Same steps for all: Steps 1 to 6 below"]
    R8 --> C
    R9 --> C
    R10 --> C
```

## Steps 1 to 6 (every release)

**Step 1. Open the builder.** Browse to `http://<kickstart-server>/ks/` and log in.

**Step 2. Fill in the form.**

| Field | What to enter |
|---|---|
| Release | RHEL 7, 8, 9 or 10 (the radio buttons at the top) |
| Install disk | `nvme0n1` for NVMe, `sda` for SATA, `vda` for KVM |
| Firmware | UEFI or Legacy BIOS |
| Admin user | for example `infra-user` |
| Root hash, Admin hash | `$6$...` strings (see "Make the hashes" below) |
| GRUB hash | the `grub.pbkdf2.sha512....` line |
| LUKS passphrase | 15+ characters. It is stored in the file as plain text |
| Sizes | **Default sizes** for real servers, **Small lab disk** for test VMs |
| Tang (optional) | Tick it, enter the Tang URL and thumbprint |

Fix every yellow warning on the right. "Still to fill in" must list nothing you care about.

**Step 3. Save it on the kickstart server.** Click **Copy**, then:
```
vi ~/ks.cfg          # paste, save
```

**Step 4. Publish it.**
```
sudo bash scripts/publish-ks.sh ~/ks.cfg
```
It refuses to publish while any `CHANGE_ME` is left, and checks the syntax where the host supports it.

**Step 5. Boot the new machine.** Attach the RHEL ISO, boot it, and at the installer menu:

| Release | At the menu |
|---|---|
| Menu has an **Install ... in FIPS mode** entry (RHEL 9.9 does) | Pick it, press `e`, add only the `inst.ks=` option below |
| No FIPS entry (RHEL 7, probably 8) | Pick **Install Red Hat Enterprise Linux N**, press `e` (UEFI) or `Tab` (BIOS), add both options below |

On the end of the `linuxefi` line add (leave out `fips=1` if the FIPS menu entry already added it; a second one does no harm):
```
fips=1 inst.ks=http://<kickstart-server>/ks/published/ks.cfg
```
Press `Ctrl+X`. The install runs with no questions and reboots. If it asks for a language, the boot line was not applied: check the spelling of `inst.ks`.

**Step 6. Check it, then clean up.**

On the new server:
```
cat /proc/sys/crypto/fips_enabled        # 1
lsblk -f                                 # crypto_LUKS present
getenforce                               # Enforcing
```
On the kickstart server (the file holds the LUKS passphrase):
```
sudo rm /var/www/html/ks/published/ks.cfg ~/ks.cfg
```

## What is different per release

| | RHEL 7 | RHEL 8 | RHEL 9 | RHEL 10 |
|---|---|---|---|---|
| FIPS menu entry | no, type `fips=1` | check your menu, else type `fips=1` | yes on 9.9 (seen in the lab) | check your menu, else type `fips=1` |
| Disk encryption | LUKS1 | LUKS2 (PBKDF2) | LUKS2 (PBKDF2) | LUKS2 (PBKDF2) |
| Make hashes with | `python` (below) | `openssl passwd -6` | `openssl passwd -6` | `openssl passwd -6` |
| Kickstart added | `install`, `auth` lines | none | none | none |
| Lab status | not yet built | not yet built | **built end to end** | not yet built |

## Make the hashes

```
# RHEL 8, 9, 10 host
openssl passwd -6
grub2-mkpasswd-pbkdf2

# RHEL 7 host (no openssl passwd -6)
python -c 'import crypt,getpass,os; print(crypt.crypt(getpass.getpass(), "$6$" + os.urandom(8).encode("hex")))'
grub2-mkpasswd-pbkdf2
```
Paste the whole `$6$...` string, and for GRUB the whole line that starts `grub.pbkdf2.sha512`.

## Optional: no passphrase at boot (Tang)

```
sudo bash scripts/setup-tang-server.sh 7500 <allowed-subnet>     # once, on the Tang server
```
Then tick **Auto-unlock with a Tang server** in Step 2 and enter the URL and the thumbprint it printed. The passphrase still works as a fallback.

## Rules

- Never turn FIPS on or off after install. Rebuild instead.
- Never commit a filled-in `ks.cfg`, real hashes or the LUKS passphrase. `scripts/push-to-github.sh` blocks them.
- Build every server from the kickstart. Do not clone a finished VM.
- Do not guess passwords on `sudo`: the STIG locks the account after 3 failures.
