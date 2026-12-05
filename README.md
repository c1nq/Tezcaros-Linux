# Tezcaros Linux

Tezcaros is mijn eigen Linux distro voor dagelijks gebruik, gebaseerd op Debian 13 (trixie). Het doel is een strak afgewerkt systeem met KDE Plasma, alles wat je nodig hebt om te programmeren, en een sterke beveiliging die standaard al aan staat. Pentest tools zitten in een apart pakket en draaien in een container, niet op de host.

De ISO wordt helemaal uit deze repo gebouwd met live-build, dus iedereen kan hem zelf opnieuw bouwen en controleren.

## Wat zit erin

De desktop is KDE Plasma 6 op Wayland met een eigen donker thema, logo, wallpaper en opstartscherm. Verder Firefox ESR, LibreOffice, Dolphin, mpv, Elisa en KeePassXC. Voor programmeren zitten gcc, clang, Python, Rust, Go, Node.js, rootless Podman, distrobox en QEMU erin. De terminal heeft zsh, tmux, starship, ripgrep, fd, bat, eza, fzf, neovim, git, lazygit en btop. VSCodium installeer je als Flatpak via de welkom setup.

De installer is Calamares. Volledige schijfversleuteling (LUKS2) staat standaard aangevinkt.

## Beveiliging

Wat er aan staat en waarom staat in [docs/dreigingsmodel.md](docs/dreigingsmodel.md). Kort gezegd: versleutelde schijf, Secure Boot via de gesigneerde shim en kernel van Debian, firewall die inkomend alles blokkeert, AppArmor, kernel en sysctl hardening, automatische beveiligingsupdates, DNS over TLS, MAC randomisatie, FIDO2 als tweede factor voor inloggen, sudo en SSH, en versleutelde back-ups met restic.

## Pakketten

| Pakket | Wat het doet |
| --- | --- |
| tezcaros-base | tz commando, branding, Plymouth thema, welkom setup |
| tezcaros-hardening | firewall, sysctl, modules, DNS over TLS, MAC randomisatie, updates, pam_u2f |
| tezcaros-desktop | KDE Plasma en de standaard programma's |
| tezcaros-dev | compilers, talen, containers, QEMU en terminal tools |
| tezcaros-pentest | optioneel, niet op de ISO: Debian pentest tools en een Kali container |

Pentest pakket installeren op een geinstalleerd systeem: `sudo apt install ./tezcaros-pentest_*.deb` en daarna `tz pentest create`.

## Het tz commando

```text
tz update       alles bijwerken
tz status       overzicht van het systeem
tz check        snelle beveiligingscontrole
tz dns portal   DNS over TLS even soepeler voor een captive portal
tz pentest      Kali container maken of openen
tz backup       versleutelde back-up met restic
tz audit        Lynis audit met rapport
```

## Zelf bouwen

Je hebt een Linux machine met Docker of Podman nodig en ongeveer 20 GB vrije ruimte.

```sh
git clone https://github.com/c1nq/tezcaros-linux.git
cd tezcaros-linux
sudo scripts/build-iso.sh
tests/boot-test.sh out/tezcaros-amd64.iso
```

Voor een build die precies te herhalen is kun je een vaste snapshot van het Debian archief gebruiken, bijvoorbeeld `TZ_SNAPSHOT=20261201T000000Z sudo -E scripts/build-iso.sh`.

GitHub Actions bouwt de ISO bij elke push naar main, test hem in QEMU en zet hem als artifact klaar.

## Testen en wat nog niet getest is

Zie [docs/testen.md](docs/testen.md). Daar staat ook hoe je de ISO veilig op een USB stick zet.

## Licenties

Mijn eigen scripts en configuratie vallen onder de GPL 3.0 of later, het logo en de wallpaper onder CC BY-SA 4.0. Wat er verder in de ISO zit staat in [docs/licenties.md](docs/licenties.md).

Tezcaros is een eigen project en heeft niks met het Debian project te maken. Debian is een geregistreerd handelsmerk van Software in the Public Interest, Inc.
