#!/bin/sh
# Installs sfos-battery-history. Run as root (devel-su) in this directory.
set -e
cd "$(dirname "$0")"
install -m 755 files/sfos-battery-history /usr/bin/sfos-battery-history
install -m 644 files/sfos-battery-history.service /usr/lib/systemd/user/sfos-battery-history.service
mkdir -p /usr/lib/systemd/user/post-user-session.target.wants
ln -sf ../sfos-battery-history.service /usr/lib/systemd/user/post-user-session.target.wants/sfos-battery-history.service
install -D -m 644 files/BatteryHistory.qml /usr/share/sfos-battery-history/BatteryHistory.qml
install -D -m 644 patch/patch.json /usr/share/patchmanager/patches/battery-history/patch.json
install -D -m 644 patch/unified_diff.patch /usr/share/patchmanager/patches/battery-history/unified_diff.patch
systemctl restart dbus-org.SfietKonstantin.patchmanager.service
echo "Installed. As the user: systemctl --user daemon-reload && systemctl --user start sfos-battery-history"
echo "Then enable \"Battery: use since unplugged\" in Settings → Patchmanager."
