#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with sudo bash $0"; exit 1; }
if [[ -n $(swapon --show --noheadings) ]]; then echo 'Swap already active; leaving it unchanged.'; exit 0; fi
[[ ! -e /swapfile ]] || { echo '/swapfile already exists; inspect it manually.'; exit 1; }
[[ $(df --output=avail -B1 / | tail -n 1) -ge 3221225472 ]] || { echo 'Need at least 3 GiB free before allocating 2 GiB swap.'; exit 1; }
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
grep -qE '^/swapfile[[:space:]]' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
free -h
