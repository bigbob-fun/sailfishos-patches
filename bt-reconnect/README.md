# Reconnect Bluetooth headsets

On a Jolla Phone 2026 with Sailfish OS 5.2.0.22, paired headsets often do not reconnect:

- **Headset switched on:** it never reaches the phone. BlueZ 5.87 turns the adapter's
  *Connectable* off at every Bluetooth power-on and relies on the kernel accept list for bonded
  devices, which does not let them in on this phone.
- **Bluetooth turned off and on in the phone:** nothing reconnects the known headsets.

Reported on the forum: [Paired Bluetooth headsets cannot reconnect](https://forum.sailfishos.org/t/37140).

Two small services fix both:

- **Connectable stays on** while Bluetooth is on, on every powered adapter (system service
  `bt-connectable`, root): when BlueZ turns it off, or when turning Bluetooth on creates the adapters
  again (`hci0` for a moment, then `hci1`), it is turned on again. *Discoverable* is left alone, so
  the phone is not visible to others. This part needs root: bluetoothd lets only root and the
  `privileged` group change adapter properties (`/etc/bluetooth/jolla.conf`:
  `DBusAuthorizedGroups=root,privileged`); from the user session `busctl set-property … Connectable`
  fails with `org.freedesktop.DBus.Error.AuthFailed`. Its messages are in the journal
  (`journalctl -u bt-connectable`).
- **Known headsets are connected** when Bluetooth is turned on, after the phone starts and when the
  adapter appears (user service `bt-reconnect`): paired, trusted devices that are headsets or
  speakers and offer audio (A2DP, HFP or HSP), three tries each. Computers are skipped even if they
  offer audio. A headset that is not nearby just fails after the tries. Devices are tried one at a
  time, one try per device and round: the controller pages only one device at a time, so a car kit
  that is out of range would otherwise make the headset fail too. What it did is logged in
  `~/.local/state/bt-reconnect.log` (the user cannot read the journal).

To check by hand:
`busctl get-property org.bluez /org/bluez/hci1 org.bluez.Adapter1 Connectable`.

## Headset forgets the pairing: switch off "Send incoming pairing requests to AppSupport"

If a headset sometimes has to be removed and paired again (Settings shows it as paired, but
connecting fails with `br-connection-key-missing`), check *Settings > Bluetooth > Send incoming
pairing requests to AppSupport*. This service cannot fix that case; switch the setting off.

With the setting on (`PairTargetAppSupport=true` in `/etc/appsupport-bridge-bt.conf`), the AppSupport
bridge can hand the headset's own reconnection to the Android Bluetooth stack instead of BlueZ, even
though the headset is paired with Sailfish only. Android has no link key for it, authentication fails
with `HCI_ERR_KEY_MISSING`, and many headsets then delete their pairing. With the setting off, the
same reconnection goes to BlueZ and the pairing is kept. Pairings started by an Android app are still
routed to Android. Details:
[forum post](https://forum.sailfishos.org/t/37140/5).

## Files

- `bt-reconnect`: the reconnect script
- `bt-reconnect.service`: its user service
- `bt-connectable`: the script that keeps the adapters connectable
- `bt-connectable.service`: its system service (root)

## Installing

As root (`devel-su`), in a directory with these files:

```sh
sh install.sh
```

`install.sh` also starts the system service `bt-connectable`. Then as the user:
`systemctl --user daemon-reload && systemctl --user restart bt-reconnect`. The RPM starts
`bt-connectable` itself.

Tested on a Jolla Phone 2026 with Sailfish OS 5.2.0.22 and Sennheiser MOMENTUM 4 headphones: with
the service, the headphones connect by themselves about 15 seconds after being switched on, and
again after Bluetooth is turned off and on.
