#!/usr/bin/env bash
#
# build-packages.sh - bouwt de Tezcaros metapakketten (.deb) uit packages/.
#
# Gebruik: scripts/build-packages.sh [uitvoermap]
# Standaard uitvoer: config/packages.chroot (daar haalt live-build ze op).

set -o errexit
set -o nounset
set -o pipefail

WORK=""

usage() {
	echo "Gebruik: $0 [uitvoermap]"
}

main() {
	[[ ${1:-} == "-h" || ${1:-} == "--help" ]] && { usage; exit 0; }

	local root out version pkg name
	root=$(cd "$(dirname "$0")/.." && pwd)
	out=${1:-$root/config/packages.chroot}
	version=$(<"$root/VERSION")
	: "${SOURCE_DATE_EPOCH:=$(git -C "$root" log -1 --format=%ct 2>/dev/null || date +%s)}"
	export SOURCE_DATE_EPOCH

	command -v dpkg-deb >/dev/null || { echo "dpkg-deb ontbreekt" >&2; exit 1; }
	mkdir -p "$out"
	WORK=$(mktemp -d)
	trap 'rm -rf "$WORK"' EXIT
	local work=$WORK

	for pkg in "$root"/packages/*/; do
		name=$(basename "$pkg")
		cp -a "$pkg" "$work/$name"

		# Versie invullen
		grep -rlZ '@VERSION@' "$work/$name" | xargs -0 -r sed -i "s/@VERSION@/${version}/g"

		# Alles onder /etc is een conffile
		if [[ -d $work/$name/etc ]]; then
			(cd "$work/$name" && find etc -type f ! -name '.keep' | sort | sed 's|^|/|') > "$work/$name/DEBIAN/conffiles"
			[[ -s $work/$name/DEBIAN/conffiles ]] || rm -f "$work/$name/DEBIAN/conffiles"
		fi
		find "$work/$name" -name '.keep' -delete

		# Vaste rechten en tijdstempels voor reproduceerbaarheid
		find "$work/$name" -type d -exec chmod 0755 {} +
		find "$work/$name" -type f ! -path '*/DEBIAN/*' -exec chmod 0644 {} +
		find "$work/$name/usr/bin" "$work/$name/usr/lib/tezcaros" -type f -exec chmod 0755 {} + 2>/dev/null || true
		chmod 0644 "$work/$name/usr/lib/tezcaros/os-release" 2>/dev/null || true
		for s in preinst postinst prerm postrm; do
			[[ -f $work/$name/DEBIAN/$s ]] && chmod 0755 "$work/$name/DEBIAN/$s"
		done
		find "$work/$name" -exec touch -h -d "@${SOURCE_DATE_EPOCH}" {} +

		dpkg-deb --root-owner-group -Zxz --build "$work/$name" "$out/${name}_${version}_all.deb" >/dev/null
		echo "gebouwd: $out/${name}_${version}_all.deb"
	done
}

main "$@"
