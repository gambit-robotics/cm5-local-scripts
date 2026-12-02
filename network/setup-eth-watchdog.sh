#!/usr/bin/env bash
# Install and start the wired-link watchdog. Usage: sudo ./setup-eth-watchdog.sh
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
install -m 0755 "$DIR/gambit-eth-watchdog.sh" /usr/local/sbin/gambit-eth-watchdog
install -m 0644 "$DIR/gambit-eth-watchdog.service" /etc/systemd/system/gambit-eth-watchdog.service
systemctl daemon-reload
systemctl enable --now gambit-eth-watchdog.service
systemctl --no-pager --lines=0 status gambit-eth-watchdog.service
