#!/usr/bin/env bash
# AgrOS's boot splash on the live ISO: the build's hook sets Plymouth on simpledrm in plymouthd.conf (none there, one
# without the setting, one with it off) and runs agros-splash's splash-theme without making the boot images, before
# mkinitcpio's own hook makes the ISO's (name order), and goes with the other build-only hooks; Plymouth and
# agros-splash in the package list, Plymouth's hook right after udev in the live boot image, and "splash" on every boot
# entry that hides the boot's text (the Console, Legacy Hardware and Fallback ones show it, without the splash)
source "$(dirname "$0")/lib.sh"
hooks=$here/archiso/airootfs/etc/pacman.d/hooks
printf '#!/bin/sh\necho "$*" >>%s/theme-calls\n' "$t" >"$t/splash-theme" && chmod +x "$t/splash-theme"
c=$t/plymouthd.conf
run() { bash "$hooks/agros-live-splash" "$c" "$t/splash-theme" || fail "the script failed"; }
run
[[ $(cat "$c") == $'[Daemon]\nUseSimpledrm=1' ]] || fail "no plymouthd.conf: not made with simpledrm: $(cat "$c")"
printf '# Administrator customizations go in this file\n[Daemon]\nTheme=bgrt\n' >"$c"; run
[[ $(sed -n '2,4p' "$c") == $'[Daemon]\nUseSimpledrm=1\nTheme=bgrt' ]] || fail "not added to [Daemon]: $(cat "$c")"
printf '[Daemon]\nUseSimpledrm=0\n' >"$c"; run
[[ $(cat "$c") == $'[Daemon]\nUseSimpledrm=1' ]] || fail "simpledrm off not turned on: $(cat "$c")"
[[ $(sort -u "$t/theme-calls") == --no-initramfs ]] || fail "splash-theme not run without the boot images: $(cat "$t/theme-calls")"
# The hook: after agros-splash goes in, before mkinitcpio's (which makes the ISO's boot images), removed after the build
h=$hooks/86-agros-live-splash.hook
grep -qx 'Target = agros-splash' "$h" && grep -qx 'Exec = /usr/bin/bash /etc/pacman.d/hooks/agros-live-splash' "$h" ||
    fail "the hook's trigger or command: $(cat "$h")"
[[ $(printf '%s\n' 90-mkinitcpio-install.hook 85-agros-splash.hook 86-agros-live-splash.hook | LC_ALL=C sort | paste -sd' ') == \
    '85-agros-splash.hook 86-agros-live-splash.hook 90-mkinitcpio-install.hook' ]] || fail "the hook runs out of order"
for f in "$h" "$hooks/agros-live-splash"; do grep -q 'remove from airootfs' "$f" || fail "${f##*/} stays on the live system"; done
# In the ISO: the packages, Plymouth's hook in the boot image
grep -qx plymouth "$here/archiso/packages_desktop.x86_64" && grep -qx agros-splash "$here/archiso/packages_desktop.x86_64" ||
    fail "Plymouth or agros-splash not in the package list"
grep -q '^HOOKS=(base udev plymouth ' "$here/archiso/airootfs/etc/mkinitcpio.conf.d/archiso.conf" ||
    fail "Plymouth's hook not right after udev in the live boot image"
# Each boot entry that hides the boot's text shows the splash, and each that shows it has no splash
for f in grub/grub.cfg grub/loopback.cfg syslinux/archiso_sys-linux.cfg syslinux/archiso_pxe-linux.cfg; do
    n=0
    while read -r l; do
        n=$((n + 1))
        if [[ $l == *" quiet "* ]]; then
            [[ $l == *" quiet splash "* ]] || fail "$f: a quiet entry without the splash: $l"
        else
            [[ $l != *splash* ]] || fail "$f: the splash on an entry that shows the boot's text: $l"
        fi
    done < <(grep -E '^\s*(linux|APPEND) .*archisobasedir' "$here/archiso/$f" | tr -d '\r')
    ((n >= 2)) || fail "$f: its boot entries not found"
done
echo "ok live-splash"
