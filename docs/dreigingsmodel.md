# Dreigingsmodel Tezcaros Linux

Dit document beschrijft waar Tezcaros tegen moet beschermen, en ook eerlijk waar het niet tegen beschermt. Alle keuzes in de hardening komen hieruit voort. Als iets in de config niet terug te leiden is naar een dreiging hieronder, hoort het er eigenlijk niet in.

## Wat beschermen we

De belangrijkste dingen op het systeem zijn persoonlijke bestanden en schoolwerk, inloggegevens (browser, SSH sleutels, wachtwoordmanager, API tokens), klantdata en rapporten van pentest opdrachten, en de integriteit van het systeem zelf. Dat laatste is belangrijk omdat een gecompromitteerde pentest laptop ook de netwerken van anderen in gevaar brengt.

## Wie zijn de aanvallers

Het gaat om een gewone gebruiker met een pentest focus, dus niet om een staat als tegenstander. De realistische aanvallers zijn een dief die de laptop meeneemt (trein, school, inbraak), malware die binnenkomt via de browser, een pakket of een script van internet, iemand op hetzelfde netwerk (openbare wifi, schoolnetwerk, hotel, een CTF of lab omgeving), en een supply chain aanval via een gecompromitteerd pakket, een Flatpak, een container image of een curl | bash installer.

## Dreigingen en maatregelen

### 1. Diefstal of verlies van het apparaat

Het risico is dat iemand de schijf uitleest of het systeem aanpast en teruglegt (evil maid).

Maatregelen: de hele rootpartitie versleuteld met LUKS2 en argon2id, standaard aangevinkt in Calamares. Swap zit als bestand binnen de versleutelde root. Secure Boot met de door Debian gesigneerde shim, GRUB en kernel. FIDO2 sleutel als tweede factor voor inloggen en sudo (pam_u2f), in te stellen in de first boot setup. Schermvergrendeling bij dichtklappen en na inactiviteit.

Restrisico: /boot is niet versleuteld zodat GRUB geen trage LUKS1 hoeft te gebruiken. De kernel is gesigneerd, maar de initramfs niet. Iemand met fysieke toegang kan dus een aangepaste initramfs neerzetten die je wachtwoord onderschept. Dit is een bekende zwakte van Debian. Echte oplossingen zijn een Unified Kernel Image met eigen Secure Boot sleutels of TPM measured boot. Dat is gepland voor later, niet voor versie 1. Een FIDO2 sleutel om de schijf te ontgrendelen zit nog niet in versie 0.1. Debian gebruikt initramfs-tools, en dat ondersteunt de FIDO2 tokens van systemd-cryptenroll niet. Daarvoor moet het systeem over op dracut, en dat test ik eerst apart. Een aanvaller die toegang heeft tot een draaiend, ontgrendeld systeem (cold boot, DMA via Thunderbolt) valt ook grotendeels buiten scope. FireWire is wel uitgeschakeld.

### 2. Malware

Het risico is code die als jouw gebruiker draait en je bestanden, sessies en sleutels steelt, of root probeert te worden.

Maatregelen: AppArmor staat aan met de profielen van Debian plus apparmor-profiles-extra. Grafische programma's van derden komen bij voorkeur als Flatpak (bubblewrap sandbox), zoals VSCodium. Kernel hardening via sysctl (onder andere kptr_restrict, dmesg_restrict, unprivileged BPF uit, ptrace scope, protected links en fifos) en bootparameters (slab_nomerge, init_on_alloc, init_on_free, page_alloc.shuffle, randomize_kstack_offset, lockdown=integrity). Ongebruikte en historisch kwetsbare kernelmodules (dccp, sctp, rds, tipc en oude bestandssystemen) zijn geblokkeerd. Automatische beveiligingsupdates via unattended-upgrades. Wayland in plaats van X11, zodat programma's niet zomaar elkaars toetsaanslagen of scherm kunnen lezen. Pentest tools draaien niet op de host maar in een container.

Restrisico: malware die als jouw gebruiker draait kan nog steeds bij alles wat jij kunt openen, zoals je home map, behalve wat in een sandbox zit. Echte isolatie tussen werk en privé zou een VM per taak vragen (zoals Qubes). Docker of rootful podman geeft root op de host, daarom is standaard rootless podman gekozen.

### 3. Kwaadaardig netwerk

Het risico is meelezen of aanpassen van verkeer, aanvallen op open poorten, en volgen via MAC adres of DNS.

Maatregelen: nftables met inkomend standaard dicht, alleen verkeer van bestaande verbindingen, loopback, ICMP en DHCPv6 mag binnen. DNS over TLS in strikte modus via systemd-resolved naar Quad9. MAC randomisatie in NetworkManager: tijdens scannen willekeurig, per netwerk een vast willekeurig adres zodat captive portals blijven werken. Geen draaiende diensten die luisteren op het netwerk (geen sshd standaard, geen avahi). Browser met gehard profiel.

Restrisico: strikte DNS over TLS werkt niet achter een captive portal, daarvoor is `tz dns portal` (tijdelijk). De DNS provider ziet nog steeds welke domeinen je opvraagt. Uitgaand verkeer is standaard open. Een uitgaande firewall per programma (opensnitch) is optioneel, omdat die voor dagelijks gebruik veel meldingen geeft.

### 4. Supply chain

Het risico is een gecompromitteerd pakket of een gecompromitteerde bouwstap waardoor elke installatie besmet is.

Maatregelen: alleen de officiële Debian archieven, gecontroleerd met de Debian keyring (apt doet dit standaard). De ISO wordt reproduceerbaar gebouwd uit deze git repo met een vaste SOURCE_DATE_EPOCH, en optioneel tegen een vaste snapshot.debian.org datum. CI bouwt de ISO en publiceert SHA256 checksums. Software die niet in Debian zit (zoals yazi) komt van een upstream release met een vastgezette SHA256 hash. Geen curl | bash installers in de build. Flathub wordt alleen gebruikt voor een beperkte lijst apps.

Restrisico: Flathub en upstream releases zijn minder streng gecontroleerd dan Debian. De eigen apt repo en metapakketten zijn nog niet met een eigen GPG sleutel gesigneerd. Dat moet gebeuren voordat de repo publiek gebruikt wordt, en de sleutel hoort op een hardware token.

## Buiten scope

Tegenstanders op staatsniveau, hardware implants, firmware aanvallen (UEFI of Intel ME), en side channel aanvallen. Anonimiteit hoort ook niet bij het doel. Daarvoor is Tails of Whonix de juiste tool, niet een dagelijks OS.
