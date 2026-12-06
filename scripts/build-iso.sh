#!/usr/bin/env bash
#
# build-iso.sh - builds the Tezcaros ISO in a debian:trixie container.
# Works on any Linux machine with Docker or Podman. live-build needs root and
# mount rights, so the container runs with --privileged.
#
# Usage: scripts/build-iso.sh            the ISO ends up in out/
#        TZ_SNAPSHOT=20261201T000000Z scripts/build-iso.sh   build against a fixed snapshot

set -o errexit
set -o nounset
set -o pipefail

readonly IMAGE="docker.io/library/debian:trixie"

main() {
	local root engine epoch
	root=$(cd "$(dirname "$0")/.." && pwd)
	engine=$(command -v podman || command -v docker || true)
	[[ -n $engine ]] || { echo "Docker or Podman is required" >&2; exit 1; }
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
	echo "Done: $root/out/tezcaros-amd64.iso"
}

main "$@"
