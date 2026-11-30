#!/usr/bin/env bash
# Run once on a fresh, dedicated Ubuntu 24.04 x64 student VPS.
set -euo pipefail
[[ $EUID -eq 0 && $# -eq 1 ]] || { echo "Usage: sudo bash $0 /path/to/deployment_key.pub"; exit 1; }
key=$(realpath "$1")
ssh-keygen -lf "$key" >/dev/null
[[ $(wc -l < "$key") -eq 1 ]] || { echo 'Expected exactly one public key'; exit 1; }
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 && $(uname -m) == x86_64 ]] || { echo 'This setup targets Ubuntu 24.04 x64'; exit 1; }
cd -- "$(dirname -- "$(realpath "$0")")"
test -f deploy_app.sh
test -f validate_archive.py
# Refuse a repeat installation rather than replace an existing server configuration.
[[ ! -e /etc/systemd/system/student-web.service ]] || { echo 'Already installed. Push updates through Actions.'; exit 1; }
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y apache2 python3 curl openssh-server sudo
id studentweb >/dev/null 2>&1 || useradd --system --home-dir /var/lib/student-web --shell /usr/sbin/nologin studentweb
id webdeploy >/dev/null 2>&1 || useradd --system --create-home --home-dir /var/lib/webdeploy --shell /bin/bash webdeploy
install -d -o studentweb -g studentweb -m 700 /var/lib/student-web
chown root:root /var/lib/webdeploy
chmod 755 /var/lib/webdeploy
install -d -o root -g root -m 755 /var/lib/webdeploy/.ssh /usr/local/lib/student-web
install -o root -g root -m 755 deploy_app.sh /usr/local/sbin/deploy-student-web
install -o root -g root -m 644 validate_archive.py /usr/local/lib/student-web/validate_archive.py
printf 'restrict,command="sudo -n /usr/local/sbin/deploy-student-web" %s\n' "$(cat "$key")" > /var/lib/webdeploy/.ssh/authorized_keys
chmod 644 /var/lib/webdeploy/.ssh/authorized_keys
printf 'webdeploy ALL=(root) NOPASSWD: /usr/local/sbin/deploy-student-web ""\n' > /etc/sudoers.d/student-web
chmod 440 /etc/sudoers.d/student-web
visudo -cf /etc/sudoers.d/student-web
# Add to an existing allowlist; do not create an allowlist that locks out the administrator.
if /usr/sbin/sshd -T | grep -q '^allowusers '; then
  printf 'AllowUsers webdeploy\n' > /etc/ssh/sshd_config.d/70-student-web.conf
fi
/usr/sbin/sshd -t
systemctl reload ssh
cat > /etc/systemd/system/student-web.service <<'UNIT'
[Unit]
Description=Student ASP.NET Core web application
After=network.target
[Service]
WorkingDirectory=/opt/student-web
ExecStart=/opt/student-web/StudentWeb --urls http://127.0.0.1:5080
User=studentweb
Group=studentweb
Environment=ASPNETCORE_ENVIRONMENT=Production
Environment=DataPath=/var/lib/student-web
Environment=DOTNET_gcServer=0
StateDirectory=student-web
StateDirectoryMode=0700
ReadWritePaths=/var/lib/student-web
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/apache2/sites-available/student-web.conf <<'APACHE'
<VirtualHost *:80>
    ProxyPass / http://127.0.0.1:5080/
    ProxyPassReverse / http://127.0.0.1:5080/
    ErrorLog ${APACHE_LOG_DIR}/student-web-error.log
    CustomLog ${APACHE_LOG_DIR}/student-web-access.log combined
</VirtualHost>
APACHE
a2enmod proxy proxy_http
a2dissite 000-default
a2ensite student-web
apache2ctl configtest
systemctl daemon-reload
systemctl enable student-web apache2
systemctl restart apache2
apt-get clean
echo 'Server ready. Apache returns 503 until the first successful Actions deployment.'
echo 'Allow TCP 22 and 80 in the IONOS firewall; keep application port 5080 private.'
