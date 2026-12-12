# Push this repo to GitHub

Tested flow for a RHEL 7 lab host (old Git 1.8) as well as newer systems.
`scripts/push-to-github.sh` does the checks and the push for you.

## One-time setup

1. **Create an empty repository** at https://github.com/new
   - Owner: `arkinfotech24`, name: `rhel-fips-stig-build`
   - Private. Do **not** tick "Add a README", "Add .gitignore" or "Add a licence".
2. **Create a personal access token** (GitHub does not accept account passwords for Git).
   - GitHub -> your avatar -> Settings -> Developer settings -> Personal access tokens.
   - Fine-grained token: select only this repository, permission **Contents: Read and write**.
   - Copy the token now; GitHub shows it once.
3. **Tell Git who you are** (once per machine):
   ```
   git config --global user.name  "Your Name"
   git config --global user.email "you@example.com"
   ```
4. Optional: remember the token for an hour so you are not asked twice:
   ```
   git config --global credential.helper 'cache --timeout=3600'
   ```

## Each time you push

```
cd ~/rhel-fips-stig-build

# Optional: save a sanitized copy of the kickstart that worked
bash scripts/sanitize-ks.sh ~/ks.cfg examples/rhel9-lab-working-ks.cfg

# Check for passwords, commit, push
bash scripts/push-to-github.sh arkinfotech24 rhel-fips-stig-build "Add RHEL 9 lab-tested kickstart"
```

When Git asks:
- **Username:** `arkinfotech24`
- **Password:** paste the **token** (nothing shows as you paste)

Then open https://github.com/arkinfotech24/rhel-fips-stig-build to confirm.

## What the script checks first

It stops, before committing anything, if it finds:

| Found | Why it stops |
|---|---|
| A real `$6$...` password hash | Root and admin hashes can be cracked offline |
| A real `grub.pbkdf2.sha512...` hash | Same |
| A `--passphrase=` that is not `CHANGE_ME...` in a `.cfg` file | The LUKS passphrase is stored in plain text |
| Any file named `ks.cfg` inside the repo folder | That is your filled-in kickstart |

Fix it with `scripts/sanitize-ks.sh`, or move the file out of the repo folder, then run the script again.

## The same thing by hand

```
cd ~/rhel-fips-stig-build
git init
git symbolic-ref HEAD refs/heads/main      # old Git has no "git init -b main"
git add -A
git status                                 # read this list before committing
git commit -m "Add RHEL FIPS/STIG kickstarts and build SOPs"
git remote add origin https://github.com/arkinfotech24/rhel-fips-stig-build.git
git push -u origin HEAD:main
```

## Problems

| Message | Meaning and fix |
|---|---|
| `unknown switch 'b'` | Git older than 2.28. Use the script, or the manual commands above. |
| `Authentication failed` | You typed the account password. Use the token. |
| `Repository not found` | The repo does not exist yet, the name is misspelled, or the token does not cover it. |
| `rejected ... non-fast-forward` | The repo was created with a README. Run `git pull origin main --allow-unrelated-histories`, resolve any clash, then push again. |
| `SSL certificate problem` | Old RHEL 7 certificates. Try `sudo yum update -y ca-certificates curl nss openssl`. |
| `Please tell me who you are` | Run the two `git config --global` lines in step 3. |
