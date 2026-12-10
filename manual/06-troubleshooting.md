# Troubleshooting

## Building

**"Not signed: AgrOS's key ... isn't in ...'s keyring".** The ISO and its checksums are fine, there's just no `.sig`.
The build signs only with AgrOS's key, the one in `agros.asc` (a `GPGKEY` in a `makepkg.conf` isn't used: the upload
refuses a signature by any other key). Import AgrOS's secret signing key into your own gpg keyring (not root's) and
build again, or upload it unsigned (without `--signed`).

**"Not signed: gpg couldn't sign with AgrOS's key ... (passphrase or pinentry not reached?)".** The key is in your
keyring, but gpg failed to sign: usually its passphrase couldn't be asked for (the build signs with `--batch`, through
gpg-agent). Unlock the key once in the same terminal, for example `echo test | gpg -u 23B6096B42D05E1E --sign
>/dev/null`, so gpg-agent has the passphrase, and build again. The ISO and its checksums are fine either way.

**"Not checked by AgrOS's CI yet: ...".** A new Hyprland (or one of its libraries) came out and AgrOS's CI hasn't
approved it yet. The build waits for that, usually the same day: build again later. "Not checked by AgrOS's CI yet:
anything (AgrOS's CI last passed its checks on Arch on ...)": its checks haven't passed for over a day (an Arch update
broke them, or CI stopped running); nothing is built until they pass again (agros's held issue says why). For a test
build, `sudo AGROS_UNGATED=1 ./buildiso.sh ...` (it can't be uploaded).

**"AgrOS's approved upstream versions couldn't be fetched".** The approved list (`agros-approved`, beside the `[agros]`
repo) can't be reached, or agros's CI hasn't published it yet (the first time: push agros first and let its CI run
once). Check your connection and `https://crimzoagra.github.io/agros/x86_64/agros-approved`.

**"AgrOS's approved upstream versions have no good signature by AgrOS's key".** The approved list was fetched but
its signature (`agros-approved.sig`, beside it) is missing or doesn't check out against `agros.asc`: agros's CI hasn't
signed it yet (push agros and let its CI run once), Pages still serves an older copy of one of the two (build again in
a few minutes), or something between you and the repo changed it. The build doesn't go on without it.

**Packages from `[agros]` aren't found.** The ISO's packages come from the `[agros]` repo
(`https://crimzoagra.github.io/agros/$arch`). Check that it's published and that you can reach it.

**"The ISO's installer couldn't be set up: AgrOS: ...".** The ISO was built, but AgrOS's settings for its installer
(`agros-calamares-config`) no longer fit the installer it has: a new one (AgrOS's rebuild of CachyOS's, from
`[agros]`) moved what the line after "AgrOS:" names. Booted, that ISO's installer wouldn't start on any machine, so it
was deleted. Bring `agros-calamares-config` up to date with the new installer's settings (in its package, under
`/etc/calamares` and `/usr/share/calamares`), or keep the installer AgrOS had until then, and build again.

**The build is slow.** By default it gets half of the CPU. Use `-a` for all of it, `-f` for a quick test build (a
lower zstd level), or `-r` to build in RAM when `/tmp` has 14 GB free (about 32 GB of RAM).

**A build stopped halfway.** The build unmounts what it mounted and leaves the work folder (`build/`) behind. The next
build deletes it first, unless you pass `-c` to resume it.

**"/usr/bin/mkarchiso was edited".** Older builds edited `/usr/bin/mkarchiso` in place (`pacman -Qkk archiso` shows it
altered); the build stops until it's restored: `sudo pacman -S archiso`.

**"Left out of the ISO, git doesn't track them".** The build copies only the files git tracks in `archiso/`. A new file
of yours: `git add` it. Older builds also left root-owned generated files in `archiso/` (the build now writes them in
its work folder); they're left out without a warning (.gitignore names them); delete them once, from the repo's folder:

```bash
cd archiso && sudo rm -rf packages.x86_64 airootfs/etc/{motd,environment,version-tag,edition-tag,gdm} \
    airootfs/etc/pacman.d/cachyos-mirrorlist \
    airootfs/etc/systemd/system/{display-manager.service,cachyos-rate-mirrors.timer}
```

## Booting

**The stick doesn't boot.** Turn off Secure Boot in the BIOS: CachyOS, and so AgrOS, doesn't boot with it on.

**It seems stuck on the splash, or on a black screen.** Give it a minute or two first: from a USB stick the live
system takes that long to start (longer on an older stick or a USB 2 port), and the splash, or on some graphics cards a
black screen, is all you see meanwhile. Still nothing after about 5 minutes: it hangs.

**It hangs or the screen stays black.** Pick **AgrOS Legacy Hardware (GPU nomodeset)** on UEFI or **AgrOS Fallback
(nomodeset)** on BIOS. Those two show the boot's text (the others hide it), so if it still hangs you see where. **AgrOS
Console (no desktop)** on UEFI starts no desktop at all: a text login (`liveuser`, no password) to look around in.

## Installing

**The installer didn't open.** Open **Install AgrOS** from the Super menu.

**There's no Install alongside, or it's greyed out.** Windows' partition is encrypted (BitLocker, or Device encryption
on many Windows 11 laptops), or there isn't 20 GB to spare on the drive. Shrink Windows' partition in Windows itself
and pick **Replace a partition** on the free space: see AgrOS's manual,
[Keeping Windows](https://github.com/CrimzoAgra/agros/blob/main/manual/02-installing.md#keeping-windows).

**The installer fails or won't start.** Each time it starts, behind its splash, it waits for the internet (up to 5
minutes, saying "Connect to the internet to install"), syncs the clock (waiting up to 30 seconds) and makes a new
package keyring with the latest Arch and CachyOS keys from the internet; if that fails it says "The installer
couldn't be set up" and stops before anything is changed. If the installer itself stops (a crash, or a window the
graphics never showed), it says "The installer closed unexpectedly". Check the internet connection and start it again
(while one is still getting ready or open, **Install AgrOS** starts no second one: it brings the open one forward). Its log,
with the computer's hardware details at the top, is `/home/liveuser/cachy-install.log`. Attach it when you [report a
problem](https://github.com/CrimzoAgra/agros/issues).

Back to the [manual's contents](../README.md#the-agros-iso-manual)
