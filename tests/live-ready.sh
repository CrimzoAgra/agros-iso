#!/usr/bin/env bash
# agros-live-ready, the live system's line on the serial port for the ISO's boot check, with systemctl and pgrep
# stand-ins: each step said as it's reached, a line now and then naming what's missing (and the failed units, the
# installer log's last line), "AGROS-LIVE-READY" only once the live session (graphical.target, the live user's Hyprland)
# and the installer (the package keys, Calamares running) are all up, then it ends. Its unit: only in a VM, after
# graphical.target, enabled there; the script executable in the ISO
source "$(dirname "$0")/lib.sh"
mkdir -p "$t/bin" "$t/up"
# (each thing up while its file is there in $t/up)
cat >"$t/bin/systemctl" <<EOF
#!/bin/sh
case "\$*" in
    "is-active graphical.target") [ -e "$t/up/graphical" ] && echo active || echo activating ;;
    "is-active pacman-init.service") [ -e "$t/up/keys" ] && echo active || echo inactive ;;
    "--failed --plain --no-legend") echo "bluetooth.service loaded failed failed Bluetooth service" ;;
esac
EOF
cat >"$t/bin/pgrep" <<EOF
#!/bin/sh
case "\$*" in
    "-u liveuser -x Hyprland") [ -e "$t/up/session" ] ;;
    "-x calamares") [ -e "$t/up/calamares" ] ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$t/bin/"*
s=$t/serial
touch "$t/up/graphical" "$t/up/keys"
PATH=$t/bin:$PATH AGROS_SERIAL=$s AGROS_POLL=0.1 AGROS_TICKS=3 \
    bash "$here/archiso/airootfs/usr/local/bin/agros-live-ready" &
pid=$!
# (stopped however the test ends: it never ends by itself before ready)
trap 'kill "$pid" 2>/dev/null; rm -rf "$t"' EXIT
sleep 1.5
grep -qx 'AGROS-LIVE: graphical ready' "$s" && grep -qx 'AGROS-LIVE: keys ready' "$s" ||
    fail "the steps up not said: $(cat "$s")"
! grep -q 'AGROS-LIVE-READY' "$s" || fail "ready with the session and the installer not up: $(cat "$s")"
grep -q '^AGROS-LIVE-WAITING: session installer; failed units: bluetooth.service; installer log: none$' "$s" ||
    fail "what's missing (and failed) not said: $(cat "$s")"
touch "$t/up/session"; sleep 1
grep -qx 'AGROS-LIVE: session ready' "$s" && ! grep -q 'AGROS-LIVE-READY' "$s" || fail "ready without the installer: $(cat "$s")"
touch "$t/up/calamares"; sleep 1
[[ $(tail -n 2 "$s") == $'AGROS-LIVE: installer ready\nAGROS-LIVE-READY' ]] || fail "not ready once all were up: $(cat "$s")"
! kill -0 "$pid" 2>/dev/null || { kill "$pid"; fail "still running once ready"; }
wait "$pid" || fail "ready, yet it failed"
[[ $(grep -c 'graphical ready' "$s") == 1 ]] || fail "a step said more than once"
# Its unit, its link in graphical.target.wants, its mode in the ISO
u=$here/archiso/airootfs/etc/systemd/system/agros-live-ready.service
grep -qx 'ConditionVirtualization=vm' "$u" && grep -qx 'After=graphical.target' "$u" &&
    grep -qx 'ExecStart=/usr/local/bin/agros-live-ready' "$u" || fail "the unit: $(cat "$u")"
l=$here/archiso/airootfs/etc/systemd/system/graphical.target.wants/agros-live-ready.service
[[ $(readlink "$l" 2>/dev/null || cat "$l") == /etc/systemd/system/agros-live-ready.service ]] || fail "the unit not enabled"
grep -qF '["/usr/local/bin/agros-live-ready"]="0:0:755"' "$here/archiso/profiledef.sh" || fail "the script not executable in the ISO"
echo "ok live-ready"
