#!/usr/bin/env bash
#
# build-iso.sh - bouwt de Tezcaros ISO in een debian:trixie container.
# Werkt op elke Linux machine met Docker of Podman. live-build heeft root en
# mount rechten nodig, daarom draait de container met --privileged.
#
# Gebruik: scripts/build-iso.sh            ISO komt in out/
#          TZ_SNAPSHOT=20261201T000000Z scripts/build-iso.sh   bouw tegen vaste snapshot

set -o errexit
set -o nounset
set -o pipefail

readonly IMAGE="docker.io/library/debian:trixie"

main() {
	local root engine epoch
	root=$(cd "$(dirname "$0")/.." && pwd)
	engine=$(command -v podman || command -v docker || true)
	[[ -n $engine ]] || { echo "Docker of Podman is nodig" >&2; exit 1; }
	epoch=$(git -C "$root" log -1 --format=%ct 2>/dev/null || date +%s)

	mkdir -p "$root/out"
	"$engine" run --rm --privileged \
		-e SOURCE_DATE_EPOCH="$epoch" \
		-e TZ_SNAPSHOT="${TZ_SNAPSHOT:-}" \
		-v "$root:/src" -w /src \
		"$IMAGE" bash -euo pipefail -c '
			apt-get update
			apt-get install -y --no-install-recommends live-build ca-certificates git dpkg-dev xz-utils
			git config --global --add safe.directory /src
			scripts/build-packages.sh
			lb clean --purge || true
			lb config
			lb build
			mv -f tezcaros-amd64.hybrid.iso out/tezcaros-amd64.iso
			cp -f tezcaros-amd64.packages out/ 2>/dev/null || true
			cd out && sha256sum tezcaros-amd64.iso > tezcaros-amd64.iso.sha256
		'
	echo "Klaar: $root/out/tezcaros-amd64.iso"
}

main "$@"
