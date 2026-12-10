#!/usr/bin/env bash
# Boots an ISO headless in QEMU with UEFI firmware (OVMF) and waits for the live system's ready line on its serial port
# (agros-live-ready: the live session up and the installer started): the ISO workflow boots each new ISO with it before
# it's published, so one that doesn't start isn't put out. The boot menu's default entry, as a PC boots it, a 4-CPU,
# 6 GB machine with a network. KVM when /dev/kvm can be opened, plain emulation otherwise (far slower: a longer wait).
# Prints the live system's progress lines as they come, and how long it took.
#   ./bootcheck.sh [<iso>] [<minutes>]   default: the newest ISO in out/desktop; 20 minutes with KVM, 90 without
# Exit 0: ready; 1: not ready in time, or QEMU stopped (the end of what it said on the serial port printed); 2: no ISO,
# QEMU or firmware. (AGROS_OVMF_DIRS: where to look for the firmware; AGROS_KVM: the KVM device; AGROS_BOOT_LIMIT: the
# wait in seconds, AGROS_POLL: seconds between looks, 5: the tests')
set -euo pipefail
src_dir=$(dirname "$(readlink -f "$0")")
iso=${1:-}
if [[ -z $iso ]]; then
    # (the build's helpers: newest_iso)
    source "$src_dir/util-msg.sh"
    source "$src_dir/util.sh"
    iso=$(newest_iso) || true
fi
[[ -f $iso ]] || { echo "No ISO to boot (${iso:-none in out/desktop})"; exit 2; }
qemu=$(command -v qemu-system-x86_64) || { echo "No QEMU (qemu-system-x86_64: Arch's qemu-system-x86, plus qemu-hw-display-virtio-gpu and -vga)"; exit 2; }
# The firmware, and a copy of its variables' store to write to: Arch's edk2-ovmf, Debian's and Ubuntu's ovmf
code='' vars=''
for d in ${AGROS_OVMF_DIRS:-/usr/share/edk2/x64 /usr/share/OVMF /usr/share/edk2-ovmf/x64}; do
    for c in OVMF_CODE.4m.fd OVMF_CODE_4M.fd OVMF_CODE.fd; do
        [[ -f $d/$c && -f $d/${c/CODE/VARS} ]] || continue
        code=$d/$c vars=$d/${c/CODE/VARS}
        break 2
    done
done
[[ -n $code ]] || { echo "No UEFI firmware for QEMU (OVMF_CODE/OVMF_VARS: Arch's edk2-ovmf)"; exit 2; }
# (the CPU the host has, with KVM; emulated, every feature QEMU can: CachyOS's kernels and packages may need x86-64-v3)
kvm=${AGROS_KVM:-/dev/kvm}
if [[ -r $kvm && -w $kvm ]]; then
    accel=(-accel kvm -cpu host) how=KVM mins=${2:-20}
else
    accel=(-accel tcg -cpu max) how="plain emulation, no KVM" mins=${2:-90}
fi
limit=${AGROS_BOOT_LIMIT:-$((mins * 60))}
t=$(mktemp -d) pid=''
trap '[[ -z $pid ]] || kill "$pid" 2>/dev/null; wait 2>/dev/null; rm -rf "$t"' EXIT
cp "$vars" "$t/vars.fd"
: >"$t/serial"
echo "Booting ${iso##*/} ($how), up to $((limit / 60)) minutes"
"$qemu" -machine q35 -m 6144 -smp 4 "${accel[@]}" \
    -drive "if=pflash,format=raw,readonly=on,file=$code" -drive "if=pflash,format=raw,file=$t/vars.fd" \
    -drive "media=cdrom,readonly=on,file=$iso" -boot d -device virtio-vga -display none \
    -serial "file:$t/serial" -nic user,model=virtio-net-pci -no-reboot >"$t/qemu.log" 2>&1 &
pid=$!
start=$SECONDS shown=0
# (what the serial port said, printable: GRUB's menu draws with escape codes)
said() { tr -cd '[:print:]\n' <"$t/serial"; }
while :; do
    lines=$(said | grep 'AGROS-LIVE' || true)
    n=$(grep -c . <<<"$lines" || true)
    if ((n > shown)); then
        tail -n "$((n - shown))" <<<"$lines" | sed "s/^/[$((SECONDS - start)) s] /"
        shown=$n
    fi
    if grep -qx 'AGROS-LIVE-READY' <<<"$lines"; then
        echo "Ready in $((SECONDS - start)) s ($how)"
        exit 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
        echo "QEMU stopped after $((SECONDS - start)) s, the live system not ready: $(tail -n 5 "$t/qemu.log")"
        said | tail -n 40
        exit 1
    fi
    if ((SECONDS - start >= limit)); then
        echo "Not ready after $((limit / 60)) minutes ($how). The end of what it said on the serial port:"
        said | tail -n 40
        exit 1
    fi
    sleep "${AGROS_POLL:-5}"
done
