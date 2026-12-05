#!/usr/bin/env bash
#
# check-packages.sh - controleert dat elk pakket uit de package lists en de
# Depends van de metapakketten echt bestaat in Debian trixie. Draait in een
# debian:trixie container met contrib en non-free-firmware aan.
#
# Gebruik: scripts/check-packages.sh

set -o errexit
set -o nounset
set -o pipefail

main() {
	local root missing=0 pkg alt ok
	root=$(cd "$(dirname "$0")/.." && pwd)

	command -v apt-cache >/dev/null || { echo "apt-cache ontbreekt" >&2; exit 1; }

	# Alle namen verzamelen: package lists plus Depends/Suggests van eigen pakketten
	mapfile -t names < <(
		{
			grep -hv '^\s*#' "$root"/config/package-lists/*.list.chroot | grep -v '^tezcaros-' || true
			for c in "$root"/packages/*/DEBIAN/control; do
				awk '/^(Depends|Recommends|Suggests):/ {sub(/^[A-Za-z]+: /,""); print}' "$c" | tr ',' '\n'
			done
		} | sed 's/([^)]*)//g; s/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' | grep -v '^tezcaros-' | sort -u
	)

	for pkg in "${names[@]}"; do
		ok=0
		# Alternatieven (a | b): een van beide is genoeg
		IFS='|' read -ra alts <<<"$pkg"
		for alt in "${alts[@]}"; do
			alt=$(echo "$alt" | xargs)
			# Echt pakket, of een virtueel pakket dat door een ander pakket wordt geleverd
			if apt-cache show "$alt" >/dev/null 2>&1; then
				ok=1
			elif [[ -n $(apt-cache showpkg "$alt" 2>/dev/null | sed -n '/^Reverse Provides:/,$p' | tail -n +2) ]]; then
				ok=1
			fi
		done
		if [[ $ok -eq 1 ]]; then
			echo "ok      $pkg"
		else
			echo "MISSING $pkg"
			missing=$((missing + 1))
		fi
	done

	echo "Totaal ontbrekend: $missing"
	[[ $missing -eq 0 ]]
}

main "$@"
