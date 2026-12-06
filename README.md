# Tezcaros Linux

Tezcaros is a Linux distribution for daily use, based on Debian 13 (trixie). The goal is a polished system with KDE Plasma, everything you need to write code, and strong security that is on by default. Pentest tools live in a separate package and run in a container, not on the host.

The ISO is built entirely from this repository with live-build, so anyone can rebuild and verify it.

## What is included

The desktop is KDE Plasma 6 on Wayland with its own dark theme, logo, wallpaper and boot screen. Also Firefox ESR, LibreOffice, Dolphin, mpv, Elisa and KeePassXC. For development there is gcc, clang, Python, Rust, Go, Node.js, rootless Podman, distrobox and QEMU. The terminal has zsh, tmux, starship, ripgrep, fd, bat, eza, fzf, neovim, git, lazygit and btop. VSCodium is installed as a Flatpak through the welcome setup.

The installer is Calamares. Full disk encryption (LUKS2) is checked by default, and the installation works offline. The installed system boots with Secure Boot on, also on firmware that only uses the EFI fallback path.

## Security

What is enabled and why is in [docs/threat-model.md](docs/threat-model.md). In short: an encrypted disk, Secure Boot through Debian's signed shim and kernel, a firewall that blocks all incoming traffic, AppArmor, kernel and sysctl hardening, automatic security updates, DNS over TLS, MAC randomization, FIDO2 as a second factor for login, sudo and SSH, and encrypted backups with restic.

## Packages

| Package | What it does |
| --- | --- |
| tezcaros-base | tz command, branding, Plymouth theme, welcome setup, EFI fallback helper |
| tezcaros-hardening | firewall, sysctl, modules, DNS over TLS, MAC randomization, updates, pam_u2f |
| tezcaros-desktop | KDE Plasma and the default applications |
| tezcaros-dev | compilers, languages, containers, QEMU and terminal tools |
| tezcaros-pentest | optional, not on the ISO: Debian pentest tools and a Kali container |

To install the pentest package on an installed system: `sudo apt install ./tezcaros-pentest_*.deb`, then `tz pentest create`.

## The tz command

```text
tz update       update everything
tz status       system overview
tz check        quick security check
tz dns portal   relax DNS over TLS for a captive portal
tz pentest      create or enter the Kali container
tz backup       encrypted backup with restic
tz audit        Lynis audit with a report
```

## Building it yourself

You need a Linux machine with Docker or Podman and about 20 GB of free space.

```sh
git clone https://github.com/c1nq/tezcaros-linux.git
cd tezcaros-linux
sudo scripts/build-iso.sh
tests/boot-test.sh out/tezcaros-amd64.iso
```

For a build that can be repeated exactly, use a fixed snapshot of the Debian archive, for example `TZ_SNAPSHOT=20261201T000000Z sudo -E scripts/build-iso.sh`.

GitHub Actions builds the ISO on every push to main and on every pull request, tests it in QEMU and keeps it as an artifact.

## Testing and what is not tested yet

See [docs/testing.md](docs/testing.md). It also explains how to write the ISO to a USB stick safely.

## Licenses

The scripts and configuration in this repository are licensed under the GPL 3.0 or later, the logo and wallpaper under CC BY-SA 4.0. Everything else in the ISO is listed in [docs/licenses.md](docs/licenses.md).

Tezcaros is an independent project and is not affiliated with the Debian project. Debian is a registered trademark of Software in the Public Interest, Inc.
