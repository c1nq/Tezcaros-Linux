# Testing

## Automated tests

`tests/static.sh` runs without network and checks every shell script with shellcheck, the syntax of the firewall rules with `nft -c`, the YAML of the Calamares config, and that the installer fixes (offline bootloader packages, shim on the EFI fallback path, the resolv.conf link) are still in place.

`scripts/check-packages.sh` checks that every package name in the package lists and in the metapackages really exists in Debian trixie. It runs in CI in a debian:trixie container, so made up or misspelled package names cannot stay in.

`tests/boot-test.sh` boots the ISO in QEMU with UEFI firmware. The kernel gets the parameter `tezcaros.ci=1`. Because of that, the `tezcaros-ci-report` service writes a report to the serial port after boot, with the state of SDDM, nftables, systemd-resolved, AppArmor and NetworkManager, the loaded firewall rules, whether the bootloader packages for an offline install are present, whether `/etc/resolv.conf` points to the systemd-resolved stub, the output of `tz check` and the Lynis hardening index. The test fails if any of those does not work.

CI also checks that `grub-efi-amd64`, `grub-efi-amd64-signed`, `shim-signed` and `efibootmgr` are in the ISO package manifest, and the build log shows the effective Calamares `settings.conf` and `bootloader.conf`.

## Manual testing in a VM

These steps are hard to automate because Calamares is a graphical installer. Do them for every new version in virt-manager, GNOME Boxes or VirtualBox with UEFI and Secure Boot on (Microsoft keys enrolled).

1. Disconnect the network of the VM. The installation must succeed offline.
2. Boot the ISO and install with Calamares on an empty virtual disk of at least 40 GB. Check that "Encrypt system" is already checked, and that Calamares asks for confirmation before it starts partitioning.
3. After the reboot, with Secure Boot still on, the Tezcaros boot screen must ask for your disk passphrase. `mokutil --sb-state` must say "SecureBoot enabled".
4. Log in. The welcome setup must start and the theme must be dark with the Tezcaros wallpaper.
5. Open Konsole and run `tz check` as your normal user. There must be no FAIL lines. Then run `sudo tz check`, which also checks the initramfs and the EFI partition.
6. Check that there is no LUKS keyfile in the initramfs on the unencrypted /boot: `sudo lsinitramfs /boot/initrd.img-$(uname -r) | grep -E 'crypto_keyfile|cryptroot/keyfiles|\.key$'`. This must be empty. Do not grep for just "key", that also matches kernel modules and `etc/default/keyboard`.
7. Check that the EFI fallback bootloader is shim: `sudo sha256sum /boot/efi/EFI/BOOT/BOOTX64.EFI /usr/lib/shim/shimx64.efi.signed` must give the same hash twice. `sudo efibootmgr -v` should show an entry for `\EFI\debian\shimx64.efi`.
8. Check the partitions with `lsblk -f`. You should see an EFI partition, an ext4 /boot and a crypto_LUKS partition.
9. Run `sudo tz audit` and keep the report in `docs/lynis/`.

For Secure Boot with QEMU, use the OVMF firmware that has the Microsoft keys (in Debian and Ubuntu that is `OVMF_CODE_4M.ms.fd` with `OVMF_VARS_4M.ms.fd`).

If an installed system ever ends up with GRUB instead of shim on the fallback path, repair it with `sudo /usr/lib/tezcaros/efi-fallback`.

## Lynis before and after

The "before" report comes from a standard Debian 13 KDE installation without Tezcaros packages, the "after" report from a Tezcaros installation in the same VM. Both go into `docs/lynis/` with the date. The index from the live session in CI is only an indication, because a live system has no encrypted disk, for example.

## What can only be tested on real hardware

This cannot be tested in a VM, so check it on your own laptop or PC after installing.

| Part | How to check |
| --- | --- |
| Wifi | Connect to your own network. If it does not work, check which firmware is missing with `sudo dmesg \| grep -i firmware` |
| MAC randomization | Compare `ip link` with the address on the sticker or in your router |
| GPU and multiple screens | Intel and AMD work with the free drivers. NVIDIA runs on nouveau by default |
| Suspend and hibernate | Close the lid and open it again. Hibernate does not work with lockdown on, that is deliberate |
| Sound, webcam, bluetooth | Just try them in the settings |
| FIDO2 key | Link it in the welcome setup, then test `sudo true` in a second terminal before you log out |
| Secure Boot | Turn it on in the firmware settings, then `mokutil --sb-state` |
| TPM | Not used yet in version 0.1 |

## NVIDIA

The official NVIDIA driver is in non-free and is built with DKMS. With Secure Boot on you have to sign that module yourself with your own MOK key. Debian explains this on wiki.debian.org/NvidiaGraphicsDrivers. Check first whether nouveau is good enough.

## Writing the ISO to a USB stick

This wipes the whole stick. Check twice that you have the right device, because a wrong letter wipes your real disk.

Verify the checksum first:

```sh
sha256sum -c tezcaros-amd64.iso.sha256
```

Plug in the stick and find out which device it is. Look at the size and the name, a stick is usually something like /dev/sdb and has TRAN usb:

```sh
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS
```

Unmount all partitions of the stick and write the ISO. Replace `/dev/sdX` with your stick, so the whole device and not a partition such as /dev/sdb1:

```sh
sudo umount /dev/sdX?* 2>/dev/null
sudo dd if=tezcaros-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync oflag=direct
sync
```

On Windows, use Rufus in DD mode, or balenaEtcher.
