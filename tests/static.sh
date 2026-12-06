#!/usr/bin/env bash
# Quick checks without network: shellcheck, nftables syntax, Calamares YAML and
# the installer fixes that must not silently disappear.
set -o errexit
set -o nounset
set -o pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

echo "== shellcheck"
shellcheck scripts/*.sh tests/*.sh auto/* config/hooks/normal/*.hook.chroot \
	packages/tezcaros-base/usr/bin/tz packages/tezcaros-base/usr/bin/tezcaros-welcome \
	packages/tezcaros-base/usr/lib/tezcaros/ci-report \
	packages/tezcaros-base/usr/lib/tezcaros/grub-install \
	packages/tezcaros-base/usr/lib/tezcaros/efi-fallback \
	packages/*/DEBIAN/preinst packages/*/DEBIAN/postinst packages/*/DEBIAN/prerm packages/*/DEBIAN/postrm

echo "== nftables syntax"
if command -v nft >/dev/null && [[ $EUID -eq 0 ]]; then
	mkdir -p /etc/tezcaros/nftables.d
	nft -c -f packages/tezcaros-hardening/etc/tezcaros/nftables.conf
else
	echo "skipped (nft or root missing)"
fi

echo "== YAML Calamares"
python3 - <<'PY'
import sys, glob
try:
    import yaml
except ImportError:
    print("skipped (python3-yaml missing)"); sys.exit(0)
for f in glob.glob("config/includes.chroot/etc/calamares/**/*.conf", recursive=True) + glob.glob("config/includes.chroot/etc/calamares/**/*.desc", recursive=True):
    yaml.safe_load(open(f)); print("ok", f)
PY

echo "== installer: offline bootloader packages and shim on the fallback path"
for p in grub-efi-amd64 grub-efi-amd64-signed shim-signed efibootmgr; do
	grep -qx "$p" config/package-lists/installer.list.chroot || { echo "missing $p in installer.list.chroot"; exit 1; }
done
hook=config/hooks/normal/9000-tezcaros-calamares.hook.chroot
grep -q 'installEFIFallback false' "$hook" || { echo "hook does not disable installEFIFallback"; exit 1; }
grep -q '/usr/lib/tezcaros/grub-install' "$hook" || { echo "hook does not set the grub-install wrapper"; exit 1; }
# shellcheck disable=SC2016
grep -q 'shimx64.efi" "$boot/BOOTX64.EFI"' packages/tezcaros-base/usr/lib/tezcaros/efi-fallback || { echo "efi-fallback does not copy shim"; exit 1; }
grep -q '^L+ /etc/resolv.conf' packages/tezcaros-hardening/usr/lib/tmpfiles.d/tezcaros-resolv.conf || { echo "resolv.conf tmpfiles rule missing"; exit 1; }

echo "All static tests passed"
