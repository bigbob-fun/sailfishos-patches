#!/bin/sh
# Run as root on the phone from the directory with the files.
set -e
install -m 755 bt-reconnect /usr/bin/bt-reconnect
install -m 644 bt-reconnect.service /usr/lib/systemd/user/bt-reconnect.service
mkdir -p /usr/lib/systemd/user/post-user-session.target.wants
ln -sf ../bt-reconnect.service /usr/lib/systemd/user/post-user-session.target.wants/bt-reconnect.service
# Connectable needs root (bluetoothd allows only root and "privileged"): a small system service.
install -m 755 bt-connectable /usr/bin/bt-connectable
install -m 644 bt-connectable.service /usr/lib/systemd/system/bt-connectable.service
mkdir -p /usr/lib/systemd/system/bluetooth.service.wants
ln -sf ../bt-connectable.service /usr/lib/systemd/system/bluetooth.service.wants/bt-connectable.service
systemctl daemon-reload
systemctl restart bt-connectable
echo OK  # then as the user: systemctl --user daemon-reload && systemctl --user restart bt-reconnect
