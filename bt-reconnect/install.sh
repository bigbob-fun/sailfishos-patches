#!/bin/sh
# Run as root on the phone from the directory with the files.
set -e
install -m 755 bt-reconnect /usr/bin/bt-reconnect
install -m 644 bt-reconnect.service /usr/lib/systemd/user/bt-reconnect.service
mkdir -p /usr/lib/systemd/user/post-user-session.target.wants
ln -sf ../bt-reconnect.service /usr/lib/systemd/user/post-user-session.target.wants/bt-reconnect.service
echo OK  # then as the user: systemctl --user daemon-reload && systemctl --user start bt-reconnect
