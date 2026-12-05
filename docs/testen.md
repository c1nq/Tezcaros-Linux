# Testen

## Automatische tests

`tests/static.sh` draait zonder netwerk en controleert alle shell scripts met shellcheck, de syntax van de firewall regels met `nft -c`, en de YAML van de Calamares config.

`scripts/check-packages.sh` kijkt of elke pakketnaam in de package lists en in de metapakketten echt bestaat in Debian trixie. Dit draait in CI in een debian:trixie container. Zo kunnen er geen verzonnen of verkeerd gespelde pakketnamen in blijven staan.

`tests/boot-test.sh` start de ISO in QEMU met UEFI firmware. De kernel krijgt de parameter `tezcaros.ci=1` mee. Daardoor schrijft de dienst `tezcaros-ci-report` na het opstarten een rapport naar de seriele poort, met de status van SDDM, nftables, systemd-resolved, AppArmor en NetworkManager, de geladen firewall regels, de uitvoer van `tz check` en de Lynis hardening index. De test faalt als een van die onderdelen niet werkt.

## Handmatig testen in een VM

Deze stappen kun je niet goed automatiseren omdat Calamares een grafische installer is. Doe ze bij elke nieuwe versie in virt-manager of GNOME Boxes met UEFI aan.

1. Boot de ISO en installeer met Calamares op een lege virtuele schijf van minstens 40 GB. Controleer dat "Schijf versleutelen" al aangevinkt staat.
2. Na de reboot moet het Tezcaros opstartscherm om je schijfwachtwoord vragen.
3. Log in. De welkom setup moet starten en het thema moet donker zijn met de Tezcaros wallpaper.
4. Open Konsole en draai `tz check`. Er mogen geen FAIL regels zijn.
5. Controleer dat er geen LUKS sleutelbestand in de initramfs op de onversleutelde /boot staat: `sudo lsinitramfs /boot/initrd.img-$(uname -r) | grep -i key`. Dit moet leeg zijn. `tz check` test dit ook. Als hier wel iets staat is dat een blokkerende fout.
6. Controleer de partities met `lsblk -f`. Je moet een EFI partitie, een ext4 /boot en een crypto_LUKS partitie zien.
7. Draai `sudo tz audit` en bewaar het rapport in `docs/lynis/`.

Secure Boot test je in een VM met de OVMF firmware die Microsoft sleutels heeft (in Debian en Ubuntu heet die `OVMF_CODE_4M.ms.fd` met `OVMF_VARS_4M.ms.fd`). Daarna moet `mokutil --sb-state` "SecureBoot enabled" geven.

## Lynis voor en na

Het "voor" rapport komt van een standaard Debian 13 KDE installatie zonder Tezcaros pakketten, het "na" rapport van een Tezcaros installatie in dezelfde VM. Beide komen in `docs/lynis/` met de datum erbij. De index uit de live sessie in CI is alleen een indicatie, want een live systeem heeft bijvoorbeeld geen versleutelde schijf.

## Wat alleen op echte hardware kan

Dit kan ik niet testen in een VM, dus dit moet je op je eigen laptop of pc controleren na de installatie.

| Onderdeel | Hoe controleren |
| --- | --- |
| Wifi | Verbinden met je eigen netwerk. Werkt het niet, kijk dan met `sudo dmesg \| grep -i firmware` welke firmware mist |
| MAC randomisatie | `ip link` vergelijken met het adres op de sticker of in je router |
| GPU en meerdere schermen | Intel en AMD werken met de vrije drivers. NVIDIA draait standaard op nouveau |
| Suspend en hibernate | Klep dicht en weer open. Hibernate werkt niet met lockdown aan, dat is bewust |
| Geluid, webcam, bluetooth | Gewoon proberen in de instellingen |
| FIDO2 sleutel | Koppelen in de welkom setup, daarna `sudo true` testen in een tweede terminal voordat je uitlogt |
| Secure Boot | In de BIOS aanzetten, daarna `mokutil --sb-state` |
| TPM | Wordt in versie 0.1 nog niet gebruikt |

## NVIDIA

De officiele NVIDIA driver zit in non-free en wordt met DKMS gebouwd. Met Secure Boot aan moet je die module zelf signeren met een eigen MOK sleutel. Debian legt dat uit op wiki.debian.org/NvidiaGraphicsDrivers. Ik raad aan om eerst te kijken of nouveau goed genoeg is.

## ISO op een USB stick zetten

Dit wist de hele stick. Controleer twee keer of je het goede apparaat hebt, want een verkeerde letter wist je echte schijf.

Eerst de checksum controleren:

```sh
sha256sum -c tezcaros-amd64.iso.sha256
```

Steek de stick erin en kijk welk apparaat het is. Let op de grootte en de naam, een stick is meestal iets als /dev/sdb en heeft TRAN usb:

```sh
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS
```

Ontkoppel alle partities van de stick en schrijf de ISO weg. Vervang `/dev/sdX` door jouw stick, dus het hele apparaat en niet een partitie zoals /dev/sdb1:

```sh
sudo umount /dev/sdX?* 2>/dev/null
sudo dd if=tezcaros-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync oflag=direct
sync
```

Op Windows gebruik je Rufus in DD modus, of balenaEtcher.
