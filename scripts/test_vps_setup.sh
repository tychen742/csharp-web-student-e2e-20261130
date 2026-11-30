#!/usr/bin/env bash
# Run only on an ephemeral Ubuntu 24.04 GitHub-hosted runner.
set -euo pipefail
key_directory=$(mktemp -d)
trap 'rm -rf "$key_directory"' EXIT
ssh-keygen -t ed25519 -N '' -f "$key_directory/deployment_key" -q
sudo apt-get update
sudo apt-get install -y openssh-server
sudo systemctl start ssh
sudo bash deploy/setup_vps.sh "$key_directory/deployment_key.pub"
# Trust this ephemeral runner's host key locally, without a network key scan.
sudo cat /etc/ssh/ssh_host_ed25519_key.pub | awk '{print "127.0.0.1 " $0}' > "$key_directory/known_hosts"
remote=(ssh -T -i "$key_directory/deployment_key" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$key_directory/known_hosts" webdeploy@127.0.0.1)
"${remote[@]}" < student-web-linux-x64.tar.gz
curl -fsS http://127.0.0.1/inventory | grep -q 'Workshop kit'
sudo python3 - <<'PY'
import sqlite3
with sqlite3.connect('/var/lib/student-web/inventory.db') as database:
    database.execute('INSERT INTO Products (Name, Quantity, Price) VALUES (?, ?, ?)', ('Persistent CI record', 13, '7.25'))
PY
"${remote[@]}" < student-web-linux-x64.tar.gz
sudo python3 - <<'PY'
import sqlite3
for path in ['/var/lib/student-web/inventory.db', '/var/backups/student-web/inventory-before-deploy.db']:
    with sqlite3.connect(path) as database:
        record = database.execute('SELECT Quantity, Price FROM Products WHERE Name = ?', ('Persistent CI record',)).fetchone()
        assert record is not None and record[0] == 13 and float(record[1]) == 7.25, (path, record)
print('PASS: first deployment, second deployment, live SQLite record, and consistent database backup')
PY
# A supplied SSH command must not bypass the fixed deployment command.
if printf 'invalid archive' | "${remote[@]}" 'touch /tmp/student-web-shell-bypass'; then
  echo 'Invalid upload unexpectedly accepted'; exit 1
fi
test ! -e /tmp/student-web-shell-bypass
curl -fsS http://127.0.0.1/health
# A valid package whose app cannot start must restore the working release.
failed_release=$(mktemp -d)
printf '#!/bin/sh\nexit 1\n' > "$failed_release/StudentWeb"
tar -czf "$key_directory/failing.tar.gz" -C "$failed_release" .
rm -rf "$failed_release"
if "${remote[@]}" < "$key_directory/failing.tar.gz"; then
  echo 'Broken app unexpectedly deployed'; exit 1
fi
for attempt in {1..30}; do
  if curl -fsS http://127.0.0.1/inventory | grep -q 'Persistent CI record'; then
    echo 'PASS: restricted SSH command and failed-app rollback preserve inventory'
    exit 0
  fi
  sleep 1
done
exit 1
