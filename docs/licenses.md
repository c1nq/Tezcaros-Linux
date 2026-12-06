# Licenses

Everything in the Tezcaros ISO must be legal to redistribute. Below is the license of each part and why it is allowed in. The full list of every package and its version ships with every build as `tezcaros-amd64.packages`, and the license text of every Debian package is on the system in `/usr/share/doc/<package>/copyright`.

## What is in the ISO

| Part | License | Allowed in |
| --- | --- | --- |
| Our own scripts, configuration and metapackages | GPL 3.0 or later | Yes, our own work |
| Logo, wallpaper, Plymouth and Calamares branding | CC BY-SA 4.0 | Yes, our own work |
| Debian packages from main (Plasma, Firefox ESR, LibreOffice, gcc, clang, Rust, Go, Node.js, Podman, QEMU, CLI tools and so on) | various, all free according to the Debian Free Software Guidelines | Yes, Debian main is free to redistribute by definition |
| Debian packages from contrib | free, but they depend on something outside main | Yes, the packages themselves are free. There is no contrib package in the package lists right now |
| Firmware from non-free-firmware (firmware-iwlwifi, firmware-realtek, firmware-amd-graphics, firmware-misc-nonfree, microcode) | not free, but redistributable | Yes, Debian only includes firmware that may be redistributed. Debian puts this firmware on its official ISOs too |
| Signed shim and GRUB (shim-signed, grub-efi-amd64-signed) | GPL and BSD style, signed by Microsoft and Debian | Yes, they come unchanged from Debian main |
| Firefox ESR name and logo | trademark of Mozilla | Yes, Debian ships Firefox ESR under that name with permission. That stays true as long as we do not modify the package |

## What is deliberately left out

| Part | License | How to get it |
| --- | --- | --- |
| Burp Suite Community | PortSwigger's own EULA, not a free license | Not in the ISO. Install it in the Kali container with `sudo apt install burpsuite`, or download it from portswigger.net. You then accept their terms yourself |
| Metasploit Framework | BSD 3 clause, but not in Debian | Through the Kali container (`tz pentest create`) |
| Ghidra | Apache 2.0, not in Debian | Through the Kali container |
| VSCodium | MIT | Flatpak from Flathub through the welcome setup. Not in the ISO so updates come through Flathub |
| Visual Studio Code by Microsoft | Microsoft's own license | Not included. VSCodium is the same code without telemetry and with a free license |
| yazi | MIT, but trixie only has the library and not the program | Not included yet. Plan: build our own package from the upstream release with a pinned SHA256 in our own apt repository |
| Kali container image | Kali is based on Debian, with a few packages of its own | Downloaded by the user from Docker Hub. We do not redistribute it |

## Watch out when making changes

Packages from `non-free` (so not `non-free-firmware`) cannot simply go into the ISO, because that section also contains things that may not be redistributed. When you add a package, first check its section with `apt-cache show <package> | grep Section`. For a section starting with `non-free/`, read the copyright file first.

The NVIDIA driver is in non-free and uses DKMS. It is not included, because you would have to sign it yourself for Secure Boot. With an NVIDIA card the free nouveau driver works by default. docs/testing.md explains how to use the official driver.
