# Reconnect Bluetooth headsets

On a Jolla Phone 2026 with Sailfish OS 5.2.0.22, paired headsets often do not reconnect:

- **Headset switched on:** it never reaches the phone. BlueZ 5.87 turns the adapter's
  *Connectable* off at every Bluetooth power-on and relies on the kernel accept list for bonded
  devices, which does not let them in on this phone.
- **Bluetooth turned off and on in the phone:** nothing reconnects the known headsets.

Reported on the forum: [Paired Bluetooth headsets cannot reconnect](https://forum.sailfishos.org/t/37140).

This user service fixes both:

- **Connectable stays on** while Bluetooth is on; when BlueZ turns it off, it is turned on again.
  *Discoverable* is left alone, so the phone is not visible to others.
- **Known headsets are connected** when Bluetooth is turned on, after the phone starts and when the
  adapter appears: paired, trusted devices that are headsets or speakers and offer audio
  (A2DP, HFP or HSP), three tries each. Computers are skipped even if they offer audio. A headset
  that is not nearby just fails after the tries.

No root is needed at run time: the user may set *Connectable* and connect devices over D-Bus.
What it did is logged in `~/.local/state/bt-reconnect.log` (the user cannot read the journal).

To check by hand:
`busctl get-property org.bluez /org/bluez/hci1 org.bluez.Adapter1 Connectable`.

## Files

- `bt-reconnect`: the script
- `bt-reconnect.service`: the user service

## Installing

As root (`devel-su`), in a directory with these files:

```sh
sh install.sh
```

Then as the user: `systemctl --user daemon-reload && systemctl --user start bt-reconnect`.

Tested on a Jolla Phone 2026 with Sailfish OS 5.2.0.22 and Sennheiser MOMENTUM 4 headphones: with
the service, the headphones connect by themselves about 15 seconds after being switched on, and
again after Bluetooth is turned off and on.
