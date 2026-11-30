# C# web starter

A small Ridgeline Supply inventory application built with ASP.NET Core Razor Pages, Entity Framework Core, and SQLite. It includes list, create, edit, delete, validation, antiforgery tokens, a health endpoint, and an order calculator. Use synthetic data: the starter has no login system and anyone who can reach it can change inventory.

## Start your own repository

Select **Use this template → Create a new repository** on GitHub. Clone your copy and install the .NET 10 SDK locally. The SDK is not required on the VPS.

```bash
dotnet run --project StudentWeb.csproj --urls http://127.0.0.1:5080
```

Open `http://localhost:5080/inventory`. Local SQLite state lives in `data/`, which Git ignores.

## Prepare a dedicated VPS

The supplied setup targets a fresh Ubuntu 24.04 x64 VPS, one app per VPS, SSH on port 22, Apache on port 80, and Kestrel bound to loopback port 5080. Do not run it on a shared server or an existing hosted website: it disables Apache's default site. A 1 GB VM can support this small app when builds run in Actions; 2 GB provides more headroom. Allow room for a 2 GB swap file and two approximately 120 MB releases. Actual application needs vary.

Run these commands in Bash on your computer (Linux, macOS, or Git Bash on Windows), replacing the examples:

```bash
VPS_HOST=203.0.113.10
VPS_ADMIN=student
ssh-keygen -t ed25519 -f ~/.ssh/csharp_web_deploy -C github-actions-student-web
```

For this dedicated automation key only, leave the passphrase empty. Use a different key for administrative SSH. Never put the private key in the repository. Verify the server host fingerprint through your IONOS console before accepting the initial SSH connection.

```bash
scp -r deploy "$VPS_ADMIN@$VPS_HOST:student_web_setup"
scp ~/.ssh/csharp_web_deploy.pub "$VPS_ADMIN@$VPS_HOST:student_web_setup/deployment_key.pub"
ssh -t "$VPS_ADMIN@$VPS_HOST" 'sudo bash ~/student_web_setup/setup_swap.sh'
ssh -t "$VPS_ADMIN@$VPS_HOST" 'sudo bash ~/student_web_setup/setup_vps.sh ~/student_web_setup/deployment_key.pub'
```

The setup requires administrative privileges and may prompt for your sudo password. It creates separate application (`studentweb`) and deployment (`webdeploy`) accounts. The deployment key can invoke only the deployment helper; it cannot open a shell or forward ports. If your server uses `AllowGroups`, also have the administrator permit the deployment account within that policy. Check both IONOS's network firewall and any active Ubuntu firewall: allow 22 and 80, and keep 5080 private. Apache initially returns 503 until the first deployment.

## Configure GitHub Actions

In your repository's **Settings → Secrets and variables → Actions**, create:

| Kind | Name | Value |
| --- | --- | --- |
| Secret | `VPS_DEPLOY_KEY` | Entire private key from `~/.ssh/csharp_web_deploy` |
| Secret | `VPS_KNOWN_HOSTS` | Pinned host-key line, obtained below over your verified admin connection |
| Variable | `VPS_HOST` | Your VPS IPv4 address, without `http://` or a path |
| Variable | `DEPLOY_ENABLED` | `true`, set last after server and secrets are ready |

Obtain the public server key without trusting a fresh network scan:

```bash
ssh "$VPS_ADMIN@$VPS_HOST" 'cat /etc/ssh/ssh_host_ed25519_key.pub' > server_host.pub
printf '%s %s\n' "$VPS_HOST" "$(cat server_host.pub)" > server_known_hosts
```

Paste `server_known_hosts` into `VPS_KNOWN_HOSTS`. You may instead use the GitHub CLI from inside your repository:

```bash
gh secret set VPS_DEPLOY_KEY < ~/.ssh/csharp_web_deploy
gh secret set VPS_KNOWN_HOSTS < server_known_hosts
gh variable set VPS_HOST --body "$VPS_HOST"
gh variable set DEPLOY_ENABLED --body true
```

Open **Actions → Build and deploy student web app → Run workflow**, selecting `main`. Future pushes to `main` deploy automatically after CRUD tests and an isolated Ubuntu server-setup/deployment test pass. The latter also checks a second deployment, SQLite backup, restricted SSH, and failed-app rollback. Build and tests run before deployment is enabled, but the deployment job is skipped until `DEPLOY_ENABLED=true`.

## Verify persistence

Open `http://YOUR_VPS_IP/inventory`, add a synthetic product, and note its values. Make a small UI change, commit, and push. After Actions finishes, refresh and verify the product survives. Reboot with `sudo reboot`; Apache, the app, and swap should start automatically. Check with:

```bash
systemctl is-active apache2 student-web
free -h
swapon --show
df -h /
sudo journalctl -u student-web -n 40 --no-pager
```

## Data and rollback

* `/opt/student-web` contains current binaries; `/opt/student-web-previous` keeps one rollback release.
* `/var/lib/student-web/inventory.db` stores SQLite data. Its WAL sidecar files and `keys/` directory are also persistent state. Deployments never replace this directory.
* `/var/backups/student-web/inventory-before-deploy.db` holds one consistent pre-deployment SQLite backup, including WAL contents, made after stopping writers. Copy backups off the VPS for disaster recovery.
* A failed startup or Apache health check restores the previous binaries if a previous release exists. A failed first deployment has no earlier app to restore. Schema migrations and database restores are deliberate administrator tasks; changing model fields does not migrate an existing database through `EnsureCreated`.

The deployer validates archive paths and sizes, rejects links and persistent-data paths, installs root-owned binaries, and runs the application without root privileges. Deployment briefly interrupts the app; this is not a zero-downtime configuration. Rebuild and deploy regularly because the self-contained package includes its own runtime security updates.

## Test the application

```bash
dotnet publish StudentWeb.csproj -c Release -o publish --self-contained false
python3 scripts/smoke_test.py ./publish/StudentWeb
```

The smoke-test launcher targets Linux/macOS apphosts. On Windows, use GitHub Actions for the full Linux deployment test, or run the script against `publish/StudentWeb.exe` with Python. Tests use a temporary SQLite database and cover CRUD, validation, antiforgery, and persistence across a restart.

Before collecting real data, add HTTPS and appropriate authentication/authorization. For a domain pointing to this VPS, configure Apache's `ServerName`, allow 443, and use a certificate tool such as Certbot. The initial IP-address-only HTTP demo is intended for synthetic classroom data.
