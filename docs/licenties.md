# Licenties

Ik wil dat alles in de Tezcaros ISO legaal verder verspreid mag worden. Hieronder staat per onderdeel wat de licentie is en waarom het erin mag. De volledige lijst met elk pakket en zijn versie komt bij elke build mee als `tezcaros-amd64.packages`, en de licentietekst van elk Debian pakket staat op het systeem in `/usr/share/doc/<pakket>/copyright`.

## Wat in de ISO zit

| Onderdeel | Licentie | Mag het erin |
| --- | --- | --- |
| Eigen scripts, config en metapakketten | GPL 3.0 of later | Ja, eigen werk |
| Logo, wallpaper, Plymouth en Calamares branding | CC BY-SA 4.0 | Ja, eigen werk |
| Debian pakketten uit main (Plasma, Firefox ESR, LibreOffice, gcc, clang, Rust, Go, Node.js, Podman, QEMU, CLI tools enzovoort) | verschillend, allemaal vrij volgens de Debian Free Software Guidelines | Ja, Debian main is per definitie vrij te verspreiden |
| Debian pakketten uit contrib | vrij, maar hangen af van iets buiten main | Ja, de pakketten zelf zijn vrij. Op dit moment zit er geen contrib pakket in de package lists |
| Firmware uit non-free-firmware (firmware-iwlwifi, firmware-realtek, firmware-amd-graphics, firmware-misc-nonfree, microcode) | niet vrij, wel verspreidbaar | Ja, Debian neemt alleen firmware op die verspreid mag worden. Debian zet deze firmware zelf ook op de officiele ISO's |
| Firefox ESR naam en logo | handelsmerk van Mozilla | Ja, Debian levert Firefox ESR met toestemming onder die naam. Zolang we het pakket niet aanpassen blijft dat zo |

## Wat er bewust niet in zit

| Onderdeel | Licentie | Hoe je het krijgt |
| --- | --- | --- |
| Burp Suite Community | eigen EULA van PortSwigger, geen vrije licentie | Niet in de ISO. Installeren in de Kali container met `sudo apt install burpsuite`, of downloaden van portswigger.net. Je gaat dan zelf akkoord met hun voorwaarden |
| Metasploit Framework | BSD 3 clause, maar niet in Debian | Via de Kali container (`tz pentest create`) |
| Ghidra | Apache 2.0, niet in Debian | Via de Kali container |
| VSCodium | MIT | Flatpak van Flathub via de welkom setup. Niet in de ISO zodat updates via Flathub lopen |
| Visual Studio Code van Microsoft | eigen licentie van Microsoft | Niet meegeleverd. VSCodium is dezelfde code zonder telemetrie en met een vrije licentie |
| yazi | MIT, maar in trixie zit alleen de library en niet het programma | Nog niet meegeleverd. Plan: eigen pakket bouwen uit de upstream release met vastgezette SHA256 in de eigen apt repo |
| Kali container image | Kali is gebaseerd op Debian, met een paar eigen pakketten | Wordt door de gebruiker zelf gedownload van Docker Hub. Wij verspreiden het niet |

## Let op bij aanpassingen

Pakketten uit `non-free` (dus niet `non-free-firmware`) mogen niet zomaar in de ISO, omdat daar ook dingen tussen zitten die niet verspreid mogen worden. Voeg je een pakket toe, kijk dan eerst in welke sectie het zit met `apt-cache show <pakket> | grep Section`. Bij een sectie met `non-free/` moet je eerst de copyright file lezen.

De NVIDIA driver zit in non-free en gebruikt DKMS. Die zit er niet in, omdat je hem dan zelf moet signeren voor Secure Boot. Met een NVIDIA kaart werkt de vrije nouveau driver standaard, voor de officiele driver staat een uitleg in docs/testen.md.
