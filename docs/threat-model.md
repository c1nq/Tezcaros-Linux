# Tezcaros Linux threat model

This document describes what Tezcaros has to protect against, and is honest about what it does not protect against. Every hardening choice comes from here. If something in the configuration cannot be traced back to a threat below, it probably does not belong there.

## What we protect

The most important things on the system are personal files and school work, credentials (browser, SSH keys, password manager, API tokens), client data and reports from pentest engagements, and the integrity of the system itself. The last one matters because a compromised pentest laptop also puts other people's networks at risk.

## Who the attackers are

The user is a regular person with a pentest focus, not someone with a nation state as an adversary. The realistic attackers are a thief who takes the laptop (train, school, burglary), malware that comes in through the browser, a package or a script from the internet, someone on the same network (public wifi, school network, hotel, a CTF or lab environment), and a supply chain attack through a compromised package, a Flatpak, a container image or a curl | bash installer.

## Threats and measures

### 1. Theft or loss of the device

The risk is that someone reads the disk, or modifies the system and puts it back (evil maid).

Measures: the whole root partition is encrypted with LUKS2 and argon2id, checked by default in Calamares. Swap is a file inside the encrypted root. Secure Boot with the shim, GRUB and kernel signed by Debian. A FIDO2 key as a second factor for login and sudo (pam_u2f), set up in the first boot setup. The screen locks when the lid closes and after inactivity.

Residual risk: /boot is not encrypted, so GRUB does not have to use slow LUKS1. The kernel is signed, but the initramfs is not. Someone with physical access can therefore plant a modified initramfs that captures your passphrase. This is a known weakness of Debian. Real solutions are a Unified Kernel Image with your own Secure Boot keys, or TPM measured boot. That is planned for later, not for version 1. Unlocking the disk with a FIDO2 key is not in version 0.1 yet. Debian uses initramfs-tools, which does not support the FIDO2 tokens of systemd-cryptenroll. That requires switching to dracut, which gets tested separately first. An attacker with access to a running, unlocked system (cold boot, DMA over Thunderbolt) is also mostly out of scope. FireWire is disabled.

### 2. Malware

The risk is code that runs as your user and steals your files, sessions and keys, or tries to become root.

Measures: AppArmor is on with Debian's profiles plus apparmor-profiles-extra. Third party graphical applications preferably come as Flatpak (bubblewrap sandbox), such as VSCodium. Kernel hardening through sysctl (among others kptr_restrict, dmesg_restrict, unprivileged BPF off, ptrace scope, protected links and fifos) and boot parameters (slab_nomerge, init_on_alloc, init_on_free, page_alloc.shuffle, randomize_kstack_offset, lockdown=integrity). Unused and historically vulnerable kernel modules (dccp, sctp, rds, tipc and old filesystems) are blocked. Automatic security updates through unattended-upgrades. Wayland instead of X11, so applications cannot simply read each other's keystrokes or screen. Pentest tools do not run on the host but in a container.

Residual risk: malware running as your user can still reach everything you can open, such as your home directory, except what is in a sandbox. Real isolation between work and private use would need a VM per task (like Qubes). Docker or rootful podman gives root on the host, which is why rootless podman is the default.

### 3. Hostile network

The risk is eavesdropping on or tampering with traffic, attacks on open ports, and tracking through the MAC address or DNS.

Measures: nftables with incoming traffic closed by default. Only traffic from existing connections, loopback, ICMP and DHCPv6 is allowed in. DNS over TLS in strict mode through systemd-resolved to Quad9, with /etc/resolv.conf always pointing to the resolved stub. MAC randomization in NetworkManager: random while scanning, a fixed random address per network so captive portals keep working. No services listening on the network (no sshd by default, no avahi). A browser with a hardened profile.

Residual risk: strict DNS over TLS does not work behind a captive portal, which is what `tz dns portal` is for (temporary). The DNS provider still sees which domains you look up. Outgoing traffic is open by default. A per application outgoing firewall (opensnitch) is optional, because it gives a lot of prompts in daily use.

### 4. Supply chain

The risk is a compromised package or build step that infects every installation.

Measures: only the official Debian archives, verified with the Debian keyring (apt does this by default). The ISO is built reproducibly from this git repository with a fixed SOURCE_DATE_EPOCH, and optionally against a fixed snapshot.debian.org date. CI builds the ISO and publishes SHA256 checksums. Software that is not in Debian (such as yazi) comes from an upstream release with a pinned SHA256 hash. No curl | bash installers in the build. Flathub is only used for a short list of apps.

Residual risk: Flathub and upstream releases are reviewed less strictly than Debian. Our own apt repository and metapackages are not signed with our own GPG key yet. That has to happen before the repository is used publicly, and the key belongs on a hardware token.

## Out of scope

Nation state adversaries, hardware implants, firmware attacks (UEFI or Intel ME), and side channel attacks. Anonymity is not a goal either. Tails or Whonix is the right tool for that, not a daily driver OS.
