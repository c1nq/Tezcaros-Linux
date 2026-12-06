#!/usr/bin/env bash
#
# check-packages.sh - checks that every package in the package lists and in the
# Depends of the metapackages really exists in Debian trixie. Runs in a
# debian:trixie container with contrib and non-free-firmware enabled.
#
# Usage: scripts/check-packages.sh

set -o errexit
set -o nounset
set -o pipefail

main() {
	local root missing=0 pkg alt ok
	root=$(cd "$(dirname "$0")/.." && pwd)

	command -v apt-cache >/dev/null || { echo "apt-cache not found" >&2; exit 1; }

	# Collect all names: package lists plus Depends/Suggests of our own packages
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
		# Alternatives (a | b): one of them is enough
		IFS='|' read -ra alts <<<"$pkg"
		for alt in "${alts[@]}"; do
			alt=$(echo "$alt" | xargs)
			# A real package, or a virtual package provided by another package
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

	echo "Total missing: $missing"
	[[ $missing -eq 0 ]]
}

main "$@"
