# 0001 Engagement workspaces and a live security score

Status: proposed
Date: 2026-12-06

This is a design document, not an implementation. Nothing here is built yet. It describes the two features that should give Tezcaros its own profile, explains the choices behind them, and gives a plan that starts small enough to finish.

## Context

Tezcaros today is a hardened Debian stable desktop: LUKS2, Secure Boot through the Debian shim, nftables with inbound closed, AppArmor, sysctl and boot parameter hardening, DNS over TLS, and a `tz` command for updates, status and a quick security check. That is a solid base, but it is also what Kicksecure, secureblue and others already do, and they do it with more people. A hardening remix on its own is not a reason for anyone to pick Tezcaros.

The target user is someone who does security work on their own laptop: a student doing labs and CTFs, a junior pentester, someone with a bug bounty side project. That person has two problems that a normal distro does not solve.

The first problem is that all engagements end up on one machine. Client A's scan results sit next to client B's credentials, a proof of concept cloned from GitHub runs as your own user with access to your SSH keys, and when the engagement is over nobody really deletes the data. Pointing a tool at the wrong IP range is one typo away, and that is a legal problem, not just a technical one.

The second problem is that you do not know how secure your own machine is right now. `tz check` prints PASS, WARN and FAIL lines, and Lynis prints a hardening index, but neither tells you what matters most for your situation, why, or what to do about it.

Two facts about the current code are relevant:

1. `tz pentest` uses distrobox with a separate home directory. Distrobox is built for the opposite of isolation. Its own documentation says: "Isolation and sandboxing are not the main aims of the project, on the contrary it aims to tightly integrate the container with the host" and "The container will have complete access to your home, pen drive, and so on". So the current setup does not really deliver what ADR 0007 (pentest in a container) intends. This design fixes that.
2. `tz check` is one bash function with hardcoded checks. It works, but it cannot explain itself, cannot be weighted, and cannot be read by another program.

## Decision

Tezcaros gets two features that work together.

**Engagement workspaces** (`tz eng`). Every engagement (a client job, a lab, a CTF, a bug bounty program) gets its own isolated workspace: a rootless Podman pod with its own tool image, its own network namespace with an outbound allow list built from the scope, its own encrypted storage, and an automatic timeline log. One command archives it, one command destroys it, and one command turns the log into a report skeleton.

**Security score** (`tz score`). The existing checks become small modules with metadata: severity, which threat from the threat model they cover, an explanation, and a fix. `tz score` turns them into a number from 0 to 100 with an explanation per point lost, `tz fix` applies the safe fixes, and a user timer keeps the score up to date and warns when it drops. When an engagement is active, the score also checks engagement specific things, like whether the scope rules are loaded and the VPN is up.

The technology for v1 is rootless Podman (already in tezcaros-dev), gocryptfs for per engagement storage, nftables inside the pod's network namespace for scope enforcement, and age for archives. Everything is in Debian trixie main. A microVM backend is a later phase, not v1.

## What already exists, and where Tezcaros differs

Being honest about this matters, because most of the individual pieces exist already.

| Project | What it does well | What it does not do |
| --- | --- | --- |
| Kali Linux | Huge tool collection, metapackages per topic, well maintained | No isolation between engagements, tools run on the host, no logging or scope control |
| Exegol | Container per project with a full toolset, optional shell logging to `/workspace/logs` (asciinema), OpenVPN or WireGuard per container | Default network mode is `host`, the isolated `nat` mode and profiles need a paid license, usually runs on rootful Docker, no encrypted per project storage, no scope enforcement, not part of an OS |
| Qubes OS | Real isolation with a VM per security domain on Xen, disposable VMs | Heavy, needs specific hardware, not aimed at pentest workflow, no engagement concept |
| Whonix | Gateway plus workstation split, all traffic forced through the gateway | Built for anonymity over Tor, not for client work |
| Lynis | Hundreds of generic audit tests, hardening index | Generic for every Unix, does not know your threat model, no fixes, not continuous |
| SysReptor, Dradis, Ghostwriter | Proper pentest reporting platforms | Server applications, they do not collect anything from your machine |

Exegol is the closest thing to the workspace idea and it is a good project. It is fair to say Tezcaros copies the "container per engagement" idea from it. The differences that make the Tezcaros version worth building are these:

1. **Scope is enforced, not just written down.** The pod can only reach what is in the scope file. Out of scope traffic is blocked and logged, so a typo shows up as a blocked attempt instead of an incident.
2. **Isolation is the default.** Rootless Podman, no host home, no host network, no device access unless you ask for it. In Exegol the safer network mode is a paid feature. In Tezcaros it is the only default.
3. **Data has a lifecycle.** Each engagement has its own encryption key. Locked engagements are unreadable even while you are logged in. Destroying an engagement destroys its key.
4. **The log becomes the report.** The timeline is structured (JSON lines), not only a terminal recording, so it can be turned into a report skeleton with scope, testing window, hosts, services and findings.
5. **It is part of the OS.** The security score knows about engagements, the firewall and AppArmor know about the pods, and the threat model covers it.

Tezcaros does not try to beat Qubes at isolation or Kali at tool coverage. It uses Kali's image for tools and keeps Lynis for deep audits (`tz audit` stays).

## Engagement workspaces

### Concepts

An engagement has a short name (`acme-2027-01`), a scope, a tool image, and a state: `active`, `locked`, `archived` or `destroyed`. All metadata lives in one file, `engagement.toml`, inside the encrypted workspace, plus a small unencrypted index so `tz eng list` works without unlocking everything.

### Layout on disk

```text
~/.local/share/tezcaros/engagements/
    index.json                 names, state, created date, image digest (no client data)
    acme-2027-01.crypt/        gocryptfs ciphertext directory
~/Engagements/acme-2027-01/    plaintext mount point, only mounted while active
    engagement.toml            client, dates, contacts, rules of engagement, scope mode
    scope.txt                  one CIDR, IP or hostname per line
    notes/                     your own notes, Markdown
    scans/                     tool output (nmap XML, ffuf JSON and so on)
    evidence/                  screenshots, files, proof
    logs/timeline.jsonl        structured event log
    logs/sessions/             optional full terminal recordings
    report/                    generated report skeleton
```

The disk is already LUKS encrypted, so gocryptfs is not there to protect against a thief. It is there for three other reasons. It separates engagements from each other, so a compromised session in engagement A cannot read engagement B when B is locked. It makes deletion reliable: removing the gocryptfs config file, which holds the encrypted master key, makes the ciphertext useless even when an SSD keeps old blocks around. And an archived engagement can be handed over or stored as is. gocryptfs runs in userspace through FUSE, so it does not need root, which fits a rootless design. It does not hide file sizes or the number of files, which is acceptable because it sits on top of LUKS.

### Runtime: one pod per engagement

```text
host (Tezcaros, your user session)
 └─ rootless podman pod "tz-acme-2027-01"   (own network namespace, pasta for outbound)
     ├─ gateway container   small Debian image, has CAP_NET_ADMIN inside the pod
     │    loads the nftables scope rules, runs the VPN (WireGuard or OpenVPN) if any
     └─ tools container     Kali image pinned by digest, NO CAP_NET_ADMIN
          /workspace -> ~/Engagements/acme-2027-01 (bind mount)
          zsh with the timeline hook
```

The two container setup is borrowed from Whonix (gateway plus workstation), but in containers instead of VMs. Containers in a Podman pod share one network namespace. The gateway sets up the firewall rules and the VPN in that namespace. The tools container uses the same namespace but has no `CAP_NET_ADMIN`, so it cannot change or flush the rules. That separation is the whole point: the program you are worried about runs in the tools container, the rules are owned by the gateway.

Nothing from the host is mounted except the workspace. No home directory, no `/run/host`, no D-Bus, no devices. GUI is opt in with `--gui`, which mounts the Wayland socket. Java tools such as Burp Suite need X11 through XWayland, which is weaker isolation (X11 clients can read each other's input), and `tz eng` says so when you turn it on. Hardware such as Wi-Fi adapters for aircrack-ng is not passed into pods in v1. Those tools keep running on the host from the tezcaros-pentest package.

### Scope enforcement

`scope.txt` holds CIDRs, IPs and hostnames. When the pod starts, the gateway resolves the hostnames once, builds an nftables set, and loads rules like these into the pod's namespace:

```text
table inet tz_scope {
    set scope4 { type ipv4_addr; flags interval; }
    set scope6 { type ipv6_addr; flags interval; }
    chain output {
        type filter hook output priority filter; policy drop;
        oifname "lo" accept
        ct state established,related accept
        udp dport 53 ip daddr <resolver> accept       DNS through the pod resolver only
        ip daddr <vpn endpoint> accept                only when a VPN is configured
        ip daddr @scope4 accept
        ip6 daddr @scope6 accept
        counter log prefix "tz-out-of-scope: " reject
    }
}
```

There are two modes. `strict` (default) blocks everything outside scope. `open` allows all outbound traffic for OSINT and downloads, and every switch between modes is written to the timeline. `tz eng status` shows the counter of blocked attempts, which is often the first sign of a typo in a target.

The limits must be clear in the documentation. This is a guard rail against mistakes, not a security boundary against the operator: you own the machine and can always switch to `open`. Hostnames are resolved at start, so targets behind a CDN or with changing DNS need IP ranges or a reload (`tz eng scope reload`). Scope enforcement only covers the pod, not tools you run on the host.

### Timeline log

The tools container starts zsh with a small `preexec` and `precmd` hook that appends one JSON line per command:

```json
{"ts":"2027-01-12T09:14:03Z","type":"cmd","cwd":"/workspace/scans","cmd":"nmap -sV -oX web.xml 10.10.20.0/24","exit":0,"dur_s":184}
```

`tz` itself adds events for engagement creation, scope changes, mode switches, VPN up and down, session start and end, and notes (`tz eng note "SQLi in /search, see evidence/sqli.png" --finding`). Full terminal recordings with asciinema or `script` are optional (`--record`), because they get large and can capture secrets typed on screen.

The log is evidence, so time must be correct. The score checks that the clock is synchronised while an engagement is active.

Two honest limits: the hook can be bypassed by a program that does not go through the shell, and it logs what you typed, including passwords passed on the command line. The documentation should say both, and the report generator should never copy raw commands into the client report without you reviewing them.

### Report skeleton

`tz eng report` reads `engagement.toml`, `scope.txt`, `timeline.jsonl`, the notes and known scan formats in `scans/`, and writes `report/report.md`:

1. Engagement details and rules of engagement, from `engagement.toml`.
2. Scope table, and blocked out of scope attempts as an internal note.
3. Testing window, from the first and last command in the timeline, per day.
4. Hosts and open services, parsed from nmap XML.
5. One finding block per note marked `--finding`, with placeholders for description, impact, CVSS, reproduction steps and remediation, plus links to the evidence files.
6. Appendix with tool versions (the pinned image digest) and the command list, for internal use.

Scan files contain data from targets, and targets can be hostile, so XML is parsed with defusedxml (python3-defusedxml in Debian) and never with a parser that expands entities. The output is plain Markdown, so you can finish it in any editor, convert it with pandoc, or later import it into SysReptor.

### Archive and destroy

`tz eng archive acme-2027-01` stops the pod, packs the workspace into one file encrypted with age (to your own key, or the key you agreed on with the client), writes a SHA256 checksum, and then destroys the engagement. `tz eng destroy` stops and removes the pod and its containers, removes the gocryptfs config file and ciphertext directory, and marks the engagement as destroyed in the index with a date. It asks you to type the engagement name to confirm. Tool images are shared between engagements and are not deleted.

## Security score

### Check modules

Every check becomes a small file in `/usr/lib/tezcaros/checks.d/`, so a check can be added or changed without touching the rest of `tz`:

```bash
# /usr/lib/tezcaros/checks.d/enc-root.sh
CHECK_ID=TZ-ENC-01
CHECK_TITLE="Root filesystem is encrypted"
CHECK_SEVERITY=critical          # critical | high | medium | low
CHECK_THREAT=T1                  # section in docs/threat-model
CHECK_WHY="Without disk encryption anyone who takes the laptop can read every file."
CHECK_FIX=manual                 # auto | manual | none
CHECK_FIX_HINT="Reinstall with encryption enabled in the installer. This cannot be added in place safely."

check() {
    is_live && return 3          # 0 pass, 1 fail, 2 warn, 3 not applicable
    root_encrypted
}
```

A check with `CHECK_FIX=auto` also defines `fix()`, which must be idempotent and must print what it will change before it changes anything. Checks run as your user. Checks that need root are marked and only run fully with `sudo tz score`. Without root they report "not checked" instead of guessing.

The score must be calculated in a way that cannot be gamed:

```text
weights: critical 25, high 10, medium 5, low 2
score  = 100 * (sum of weights passed) / (sum of weights applicable)
cap    = any failed critical check caps the score at 49
warn   = counts as half the weight
```

The cap means a system without disk encryption can never look "mostly fine" because it passes twenty small checks. Checks that do not apply (a live session, no Wi-Fi hardware) are left out of the total instead of counted as passed.

You can accept a risk on purpose: `tz score accept TZ-NET-03 --reason "sshd needed for homelab"`. Accepted risks are left out of the score but always listed under the number, with the reason and date, so the score does not hide them.

### CLI

```text
tz score                    number, grade, and the three changes that gain the most points
tz score --all              every check with its result
tz score --json             machine readable output, for the timer, the widget and CI
tz score explain TZ-ENC-01  why the check exists, which threat, how to fix
tz score accept ID --reason "..."
tz score accept --list | --remove ID
tz fix ID [--dry-run]       apply one automatic fix
tz fix --all-safe           apply every automatic fix rated safe, after showing the list
tz check                    stays, same checks, plain PASS/WARN/FAIL list, exit 1 on FAIL
```

Example output:

```text
$ tz score
Tezcaros security score: 82/100

  -10  TZ-NET-02  DNS over TLS is opportunistic, not strict      tz fix TZ-NET-02
   -5  TZ-UPD-01  14 updates waiting                             tz update
   -2  TZ-AUTH-02 No FIDO2 key enrolled for sudo                 tezcaros-welkom

Accepted risks: TZ-NET-03 (sshd needed for homelab, 2026-12-20)
Engagement acme-2027-01 active: scope rules loaded, VPN up, clock synced
```

### Keeping it live

A systemd user timer runs `tz score --json` every hour and after resume, writes the result to `$XDG_RUNTIME_DIR/tezcaros/score.json`, and sends a desktop notification only when the score drops or a critical check fails. There is no daemon that runs all the time. A Plasma widget that reads the JSON file is a later phase. CI already runs `tz check` in the boot test, and can run `tz score --json` to catch hardening regressions in the ISO.

### Engagement checks

While an engagement is active, extra checks with their own ID range (`TZ-ENG-*`) are added: scope rules are loaded in the pod, the VPN is up if one is configured, the workspace is mounted from gocryptfs and not from a plain directory, the clock is synchronised, the tool image matches the pinned digest, and no other engagement is mounted at the same time (unless you allowed it). This is where the two features meet, and it is the part nobody else has.

## Threat model fit

The current threat model (`docs/dreigingsmodel.md`) has four threats. This design touches all four and adds a fifth.

**T1 theft or loss.** Locked engagements add a second layer: if the laptop is stolen while you are logged in and the screen is unlocked, only the active engagement is readable.

**T2 malware.** The most likely way malware gets onto a pentest laptop is through the work itself: exploit code from GitHub, tools downloaded during an engagement, or a malicious response from a target that hits a bug in a parser. In a pod without your home directory, a compromised tool does not get your SSH keys, browser sessions or other clients' data. The limit is the shared kernel. A kernel exploit escapes a container. Rootless Podman means that escape lands as your user, not root, but it is still an escape.

**T3 hostile network.** Client and lab networks are hostile by definition. The pod has its own network namespace, so a VPN to a lab only carries the pod's traffic and not your whole desktop.

**T4 supply chain.** Tool images are pinned by digest, the digest is recorded per engagement, and updating the image is an explicit action. A compromised Kali image would still be dangerous, but only inside its pod.

**T5 operator error (new).** Attacking something out of scope, mixing data between clients, and keeping client data longer than the contract allows. This is a real risk for anyone doing security work and it is the main reason for scope enforcement, per engagement keys and the destroy command. It should be added to the threat model when this design is accepted.

Out of scope for this design: analysing real malware samples. A container is not the right boundary for that. Use a full VM until the microVM backend exists, and even then treat it with care.

## Alternatives considered

| Option | For | Against | Verdict |
| --- | --- | --- | --- |
| Rootless Podman pod | In Debian (Podman 5.4.2 in trixie), already in tezcaros-dev, OCI images so the Kali image works, no root needed, pods give the gateway split for free | Shares the host kernel, rootless networking (pasta) has edge cases | **v1 backend** |
| systemd-nspawn | In Debian, strong integration with systemd, good for Debian rootfs built with debootstrap or mkosi | Needs root for the normal setup, no OCI image ecosystem, so no ready Kali image, less known so harder to get help | Not for v1 |
| microVM (QEMU `-M microvm`) | Separate kernel, real isolation, QEMU is already in tezcaros-dev | More work for storage, networking and GUI, slower start, more RAM | **Phase 6**, for untrusted binaries |
| Firecracker or libkrun (`krun` runtime for Podman) | Fast microVMs, libkrun plugs into Podman | Firecracker is not in Debian, libkrun is only in Debian unstable and not in trixie | Look again when it reaches stable |
| Full VMs per engagement (Qubes style) | Best isolation | Heavy for a laptop, slow, a lot to build | No |
| Keep distrobox | Already works | Built for integration, not isolation, full home access | Replace |
| Reuse Exegol | Mature tool images and wrapper | Rootful Docker by default, the isolated network mode is paid, not integrated with the OS | Learn from it, do not depend on it |

For the timeline and report code: `tz` stays a bash dispatcher, but `tz eng` and `tz score` are written in Python 3 with only the standard library plus python3-defusedxml. Parsing TOML (tomllib is in Python 3.13), JSON and XML in bash is fragile, and Python is already on every Debian desktop. The check modules stay bash, because most checks are one or two shell commands.

## Plan

The plan is ordered so every phase gives something usable on its own, and so the risky parts are tested before a lot is built on them. The estimates assume a few evenings a week next to school, and they will probably be too optimistic.

| Phase | What | Done when | Rough size |
| --- | --- | --- | --- |
| 0 | Spikes, see below | Both spikes answer yes or no with a test script | 1 to 2 weeks |
| 1 | Check modules: move the current `tz check` checks to `checks.d/`, add metadata, `tz score` text output, `tz score explain` | `tz check` output is unchanged, `tz score` gives a number, static tests pass | 2 weeks |
| 2 | Score extras: `--json`, `tz fix` for three safe checks (DoT strict, auto updates, Flatpak home access), accepted risks, user timer with notification | Boot test in CI runs `tz score --json` | 2 weeks |
| 3 | Engagement MVP: `tz eng new/enter/list/lock/destroy`, one tools container, gocryptfs workspace, no host mounts, no scope yet | You can do a HTB or TryHackMe box fully inside an engagement | 3 weeks |
| 4 | Timeline hook, notes, `tz eng report` with nmap import | A finished lab gives a report skeleton you would actually use | 2 to 3 weeks |
| 5 | Pod with gateway, scope enforcement, VPN in the gateway, `TZ-ENG-*` checks, `tz eng archive` with age | Out of scope traffic is blocked and shows up in `tz eng status` | 3 to 4 weeks |
| 6 | Later, only if 1 to 5 hold up: Plasma widget, microVM backend, SysReptor export | | open |

Phase 1 and 2 are useful even if the workspace part turns out to be too much work. Phase 3 replaces the current distrobox setup, so after phase 3 ADR 0007 is actually delivered.

## What to prototype first

Two things can break this design, so they are tested first, each as a small script in `tests/spikes/` that passes or fails.

**Spike 1: scope rules in a rootless pod.** Create a rootless pod, start a gateway container with `--cap-add NET_ADMIN` that loads a small nftables set, and a tools container in the same pod with all capabilities dropped. The test passes when all four are true: the tools container reaches an address in scope, it cannot reach an address outside scope, `nft flush ruleset` inside the tools container fails with a permission error, and the blocked attempt shows up in the gateway's counter. If nftables inside a rootless pod network namespace does not behave as expected with pasta, the fallback is a rootful gateway, and that changes the design, so this must be known before phase 5.

**Spike 2: gocryptfs workspace in a rootless container.** Mount a gocryptfs directory on the host, bind mount it into a rootless container with `--userns=keep-id`, write files from inside, unmount, and check that the files are readable again after remounting and unreadable after the config file is removed. This answers the permission and user namespace questions before phase 3.

After the spikes, the first real code is phase 1, because it improves a feature that already ships and has the least risk.

## Consequences

Tezcaros gets a profile that is easy to explain in one sentence: a Debian desktop that keeps every security engagement isolated, scoped and logged, and tells you how secure the machine itself is. That is different from Kali (tools, no isolation), Qubes (isolation, no workflow) and Kicksecure (hardening, no workflow).

The cost is more code to maintain: a Python part in `tz`, a gateway image, check modules, and tests for all of it. Kicksecure's lesson on maintainability applies: every feature needs an automatic test or it will rot. Each phase therefore includes its tests in the "done when" column, and phase 6 only starts if the earlier phases stay green in CI.

`tz pentest` stays for a transition period and prints a pointer to `tz eng`. The tezcaros-pentest package description and ADR 0007 must be updated when phase 3 lands, and the threat model gets T5.

## Sources

1. [Distrobox: project page, isolation and security notes](https://distrobox.it/)
2. [Exegol documentation: start action, logging, VPN, network modes and license limits](https://docs.exegol.com/wrapper/cli/start)
3. [Help Net Security: Exegol, open source hacking environment (March 2025)](https://www.helpnetsecurity.com/2025/03/31/exegol-open-source-hacking-environment/)
4. [Debian package tracker: libkrun (only in unstable)](https://tracker.debian.org/pkg/libkrun)
5. [Debian sources: podman 5.4.2 in trixie](https://sources.debian.org/src/podman/5.4.2%2Bds1-2/version)
6. [SysReptor on GitHub](https://github.com/Syslifters/sysreptor)
7. [Kali Linux: metapackages](https://www.kali.org/docs/general-use/metapackages/)
8. [Kicksecure: maintainability](https://www.kicksecure.com/wiki/Dev/maintainability)
9. Tezcaros threat model: [docs/dreigingsmodel.md](../dreigingsmodel.md)
