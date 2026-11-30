#!/usr/bin/env bash
# Root-owned forced SSH command; accepts one build archive on stdin.
set -euo pipefail
umask 077
[[ $EUID -eq 0 && $# -eq 0 ]] || exit 1
exec 9>/run/lock/student-web-deploy.lock
flock -n 9 || { echo 'Another deployment is active.'; exit 1; }
work=$(mktemp -d /opt/.student-web-release.XXXXXX)
archive=$(mktemp /tmp/student-web-upload.XXXXXX)
switched=0
had_previous=0
stopped=0
finish() {
  result=$?
  trap - EXIT
  if [[ $result -ne 0 && $switched -eq 1 ]]; then
    systemctl stop student-web || true
    rm -rf -- /opt/student-web
    if [[ $had_previous -eq 1 ]]; then
      mv /opt/student-web-previous /opt/student-web
      systemctl start student-web || true
    fi
    echo 'Deployment failed; previous app restored if available. Database retained.' >&2
  elif [[ $result -ne 0 && $stopped -eq 1 && -x /opt/student-web/StudentWeb ]]; then
    systemctl start student-web || true
  fi
  rm -rf -- "$work"
  rm -f -- "$archive"
  exit "$result"
}
trap finish EXIT
head -c 104857601 > "$archive"
[[ $(stat -c %s "$archive") -le 104857600 ]] || { echo 'Upload exceeds 100 MiB'; exit 1; }
python3 /usr/local/lib/student-web/validate_archive.py "$archive" "$work"
chown -R root:root "$work"
find "$work" -type d -exec chmod 755 {} +
find "$work" -type f -exec chmod 644 {} +
chmod 755 "$work/StudentWeb"
install -d -o root -g root -m 700 /var/backups/student-web
# Stop writers before the backup so it represents the exact pre-update state.
stopped=1
systemctl stop student-web
python3 - <<'PYTHON'
import sqlite3
from pathlib import Path
source = Path('/var/lib/student-web/inventory.db')
if source.exists():
    with sqlite3.connect(f'file:{source}?mode=ro', uri=True) as database:
        with sqlite3.connect('/var/backups/student-web/inventory-before-deploy.db') as backup:
            database.backup(backup)
PYTHON
rm -rf -- /opt/student-web-previous
if [[ -d /opt/student-web ]]; then
  mv /opt/student-web /opt/student-web-previous
  had_previous=1
fi
switched=1
mv "$work" /opt/student-web
systemctl start student-web
for attempt in {1..30}; do
  if curl --max-time 3 -fsS http://127.0.0.1/health >/dev/null &&
     curl --max-time 3 -fsS http://127.0.0.1/inventory >/dev/null; then
    switched=0
    echo 'Deployment healthy through Apache; SQLite data preserved.'
    exit 0
  fi
  sleep 1
done
exit 1
