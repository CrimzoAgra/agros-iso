#!/usr/bin/env bash
# bootcheck.sh, the ISO's boot in QEMU before it's published, with QEMU a stand-in that writes what a live system would
# on the serial port: ready (exit 0, how long said, the live system's lines passed on), KVM when its device can be
# opened (the host's CPU), plain emulation otherwise (every CPU feature QEMU has: CachyOS's x86-64-v3 builds); UEFI
# firmware, a copy of its variables written, never the system's; the ISO as a CD, no window, the serial port to a file.
# Not ready in time, or QEMU gone: exit 1 with the end of what it said. No ISO, QEMU or firmware: exit 2
source "$(dirname "$0")/lib.sh"
mkdir -p "$t/bin" "$t/ovmf"
: >"$t/agros.iso"
printf 'code' >"$t/ovmf/OVMF_CODE.4m.fd"; printf 'vars' >"$t/ovmf/OVMF_VARS.4m.fd"
# (QEMU: its arguments noted; then, by $QEMU_DOES, what the live system says on the serial file and how long it runs)
cat >"$t/bin/qemu-system-x86_64" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$@" >"$t/args"
# (the firmware's variables written, as QEMU does)
while (("\$#")); do [[ \$1 == -serial ]] && serial=\${2#file:}; [[ \$1 == if=pflash,format=raw,file=* ]] && echo written >>"\${1##*file=}"; shift; done
s() { printf '%s\r\n' "\$1" >>"\$serial"; }
printf '\e[2J\e[1;1HGNU GRUB  version 2.16\r\n' >>"\$serial"
case \$QEMU_DOES in
    ready) s 'AGROS-LIVE: up, waiting'; sleep 1; s 'AGROS-LIVE: graphical ready'; s 'AGROS-LIVE-READY'; sleep 30 ;;
    hang) s 'AGROS-LIVE: up, waiting'; s 'AGROS-LIVE-WAITING: installer; failed units: none'; sleep 30 ;;
    crash) echo 'qemu: could not load kernel' >&2; exit 1 ;;
esac
EOF
chmod +x "$t/bin/qemu-system-x86_64"
export PATH=$t/bin:$PATH AGROS_OVMF_DIRS="$t/none $t/ovmf" AGROS_POLL=1
run() { bash "$here/bootcheck.sh" "$t/agros.iso"; }

# Ready, with KVM
: >"$t/kvm"
rc=0; out=$(QEMU_DOES=ready AGROS_KVM=$t/kvm run) || rc=$?
((rc == 0)) || fail "ready, yet exit $rc: $out"
grep -q '^Ready in [0-9]* s (KVM)$' <<<"$out" || fail "how long it took not said: $out"
grep -q '\] AGROS-LIVE: graphical ready$' <<<"$out" || fail "the live system's lines not passed on: $out"
args=$(paste -sd' ' "$t/args")
for a in '-accel kvm -cpu host' "-drive if=pflash,format=raw,readonly=on,file=$t/ovmf/OVMF_CODE.4m.fd" \
    "-drive media=cdrom,readonly=on,file=$t/agros.iso" '-display none' '-serial file:' '-no-reboot' '-boot d'; do
    [[ $args == *"$a"* ]] || fail "QEMU not started with $a: $args"
done
[[ $args != *"file=$t/ovmf/OVMF_VARS.4m.fd"* && $args == *'/vars.fd'* ]] || fail "the firmware's own variables file given to QEMU to write: $args"
[[ $(cat "$t/ovmf/OVMF_VARS.4m.fd") == vars ]] || fail "the system's firmware variables file written to"
# Without KVM (its device not there): plain emulation, every CPU feature, a longer wait
rc=0; out=$(QEMU_DOES=ready AGROS_KVM=$t/no-kvm run) || rc=$?
((rc == 0)) && grep -q 'plain emulation' <<<"$out" || fail "no KVM: exit $rc, $out"
grep -qx -- '-cpu' "$t/args" && grep -qx max "$t/args" && grep -qx tcg "$t/args" && ! grep -qx kvm "$t/args" ||
    fail "no KVM, yet not emulated with every CPU feature: $(paste -sd' ' "$t/args")"
grep -q 'up to 90 minutes' <<<"$out" || fail "no KVM: not the longer wait: $out"
# Not ready in time: exit 1, the end of the serial port's text (escape codes out), QEMU stopped
rc=0; out=$(QEMU_DOES=hang AGROS_KVM=$t/kvm AGROS_BOOT_LIMIT=3 run) || rc=$?
((rc == 1)) || fail "never ready, yet exit $rc: $out"
grep -q '^Not ready after' <<<"$out" && grep -qF 'AGROS-LIVE-WAITING: installer; failed units: none' <<<"$out" ||
    fail "what it said not shown: $out"
[[ $out != *$'\e'* && $out != *$'\r'* ]] || fail "the serial text not cleaned of escape codes"
sleep 1
! pgrep -f "$t/bin/qemu-system-x86_64" >/dev/null || fail "QEMU left running"
# QEMU stopped by itself: exit 1 at once, its message said
SECONDS=0 rc=0; out=$(QEMU_DOES=crash AGROS_KVM=$t/kvm AGROS_BOOT_LIMIT=60 run) || rc=$?
((rc == 1 && SECONDS < 20)) && grep -q 'could not load kernel' <<<"$out" || fail "QEMU gone: exit $rc after $SECONDS s: $out"
# Nothing to boot with: exit 2
rc=0; out=$(AGROS_OVMF_DIRS=$t/none run) || rc=$?
((rc == 2)) && grep -q 'No UEFI firmware' <<<"$out" || fail "no firmware: exit $rc, $out"
rc=0; out=$(bash "$here/bootcheck.sh" "$t/missing.iso") || rc=$?
((rc == 2)) || fail "no ISO: exit $rc, $out"
rc=0; out=$(PATH=/usr/bin:/bin bash -c "command -v qemu-system-x86_64 >/dev/null && exit 9; bash '$here/bootcheck.sh' '$t/agros.iso'") || rc=$?
((rc == 2 || rc == 9)) || fail "no QEMU: exit $rc, $out"
# The workflow runs it on each new ISO before the publish job, a failure stopping it
wf=$here/.github/workflows/iso.yml
b=$(grep -n '^      - name: Boot check$' "$wf" | cut -d: -f1) u=$(grep -n '^      - name: The ISO, for the publish job$' "$wf" | cut -d: -f1)
[[ -n $b && -n $u ]] && ((b < u)) || fail "the boot check isn't before the ISO goes to the publish job"
grep -q '\./bootcheck\.sh "\$iso" || rc=\$?' <<<"$(sed -n "$b,${u}p" "$wf")" || fail "the workflow doesn't run bootcheck.sh on the ISO"
echo "ok bootcheck"
