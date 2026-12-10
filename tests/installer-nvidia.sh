#!/usr/bin/env bash
# The installer's greetd step (agros-calamares-config's shellprocess_greetd.conf, run in the new system) on a PC with an
# NVIDIA graphics card: agros-nvidia installed (the boot no longer waits for the first login's optional button), the
# splash set without the boot images, which agros-nvidia's install makes, once; it failing, said and the images made
# here. Any other card (an NVIDIA device that isn't a display controller too): the splash with its boot images, nothing
# installed. Its command run as written, every path in it moved under a throwaway root, the tools stand-ins
source "$(dirname "$0")/lib.sh"
cfg=$here/archiso/airootfs/usr/local/bin/agros-calamares-config
# The step's command: the block under "command: |" in its heredoc
cmd=$(tr -d '\r' <"$cfg" | sed -n "/^cat >\"\$mods\/shellprocess_greetd.conf\" <<'CONF'$/,/^CONF$/p" |
    sed -n '/^ - command: |$/,/^i18n:$/p' | sed '1d;$d')
[[ $cmd == *"agros-nvidia"* ]] || fail "the greetd step's command not found, or it doesn't install agros-nvidia"
r=$t/root
# (every absolute path it names moved under $r: none it names is of another kind, which would be left on the real system;
# its comments aside)
! grep -v '^ *#' <<<"$cmd" | grep -E '(^|[ =<>])/(var|boot|home|root|opt|srv|mnt|run|lib|bin|sbin)\b' || fail "a path the test doesn't move"
cmd=$(sed -E "s#(^|[ =<>])/(etc|usr|tmp|\.snapshots)#\1$r/\2#g" <<<"$cmd")
mkdir -p "$t/bin" "$r/usr/lib/agros" "$r/etc/greetd/caelestia-greeter" "$r/etc/systemd/system" "$r/usr/lib/systemd/system" "$r/tmp"
for x in boot-menu splash-theme; do printf '#!/bin/sh\necho "%s $*" >>%s/calls\n' "$x" "$t" >"$r/usr/lib/agros/$x"; done
for x in pacman mkinitcpio; do printf '#!/bin/sh\necho "%s $*" >>%s/calls\nexit ${%s_RC:-0}\n' "$x" "$t" "${x^^}" >"$t/bin/$x"; done
printf '#!/bin/sh\nexit 1\n' >"$t/bin/snapper"
printf '#!/bin/sh\n:\n' >"$t/bin/paccache"
printf '#!/bin/sh\n[ "$1" = -n ] && cat %s/lspci\n' "$t" >"$t/bin/lspci"
chmod +x "$t/bin/"* "$r/usr/lib/agros/"*
run() { rm -f "$t/calls"; PATH=$t/bin:$PATH sh -c "$cmd" >"$t/out" 2>&1 || fail "the step failed: $(cat "$t/out")"; }
calls() { paste -sd'|' "$t/calls"; }
# An NVIDIA display controller (VGA, 0300; a 3D controller, 0302, as on laptops): installed, the splash without images
printf '%s\n' '00:02.0 0300: 8086:a7a0 (rev 04)' '01:00.0 0302: 10de:28e0 (rev a1)' '01:00.1 0403: 10de:22be (rev a1)' >"$t/lspci"
run
[[ $(calls) == "boot-menu |splash-theme --no-initramfs|pacman -S --noconfirm agros-nvidia" ]] ||
    fail "NVIDIA: not installed with the splash before it, its images left to it: $(calls)"
PACMAN_RC=1 run
[[ $(calls) == "boot-menu |splash-theme --no-initramfs|pacman -S --noconfirm agros-nvidia|mkinitcpio -P" ]] &&
    grep -q '^AgrOS: the early NVIDIA driver not installed' "$t/out" || fail "NVIDIA, failed: not said, or no boot images: $(calls)"
# Another card, an NVIDIA device that isn't one for display (its audio): the splash as before, nothing installed
printf '%s\n' '00:02.0 0300: 8086:a7a0 (rev 04)' '01:00.1 0403: 10de:22be (rev a1)' >"$t/lspci"
run
[[ $(calls) == "boot-menu |splash-theme " ]] || fail "no NVIDIA card: $(calls)"
# (the rest of the step still done: the login screen enabled)
[[ -L $r/etc/systemd/system/display-manager.service ]] || fail "the step's last part not run"
echo "ok installer-nvidia"
