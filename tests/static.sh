#!/usr/bin/env bash
# Snelle controles zonder netwerk: shellcheck, nftables syntax en YAML van Calamares.
set -o errexit
set -o nounset
set -o pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

echo "== shellcheck"
shellcheck scripts/*.sh tests/*.sh auto/* config/hooks/normal/*.hook.chroot \
	packages/tezcaros-base/usr/bin/tz packages/tezcaros-base/usr/bin/tezcaros-welkom \
	packages/tezcaros-base/usr/lib/tezcaros/ci-report \
	packages/*/DEBIAN/preinst packages/*/DEBIAN/postinst packages/*/DEBIAN/prerm packages/*/DEBIAN/postrm 2>/dev/null \
	|| { shellcheck scripts/*.sh tests/*.sh; exit 1; }

echo "== nftables syntax"
if command -v nft >/dev/null && [[ $EUID -eq 0 ]]; then
	mkdir -p /etc/tezcaros/nftables.d
	nft -c -f packages/tezcaros-hardening/etc/tezcaros/nftables.conf
else
	echo "overgeslagen (nft of root ontbreekt)"
fi

echo "== YAML Calamares"
python3 - <<'PY'
import sys, glob
try:
    import yaml
except ImportError:
    print("overgeslagen (python3-yaml ontbreekt)"); sys.exit(0)
for f in glob.glob("config/includes.chroot/etc/calamares/**/*.conf", recursive=True) + glob.glob("config/includes.chroot/etc/calamares/**/*.desc", recursive=True):
    yaml.safe_load(open(f)); print("ok", f)
PY
echo "Alle statische tests geslaagd"
