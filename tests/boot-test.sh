#!/usr/bin/env bash
#
# boot-test.sh - start de ISO in QEMU (UEFI), wacht tot de live sessie volledig
# is opgestart en controleert het rapport dat tezcaros-ci-report naar de seriele
# poort ttyS1 schrijft (ttyS0 is de console met getty). Kernel en initrd worden uit de ISO gehaald zodat we de
# parameter tezcaros.ci=1 kunnen meegeven zonder het bootmenu te bedienen.
#
# Gebruik: tests/boot-test.sh pad/naar/tezcaros-amd64.iso [timeout_seconden]

set -o errexit
set -o nounset
set -o pipefail

main() {
	local iso=${1:?gebruik: $0 <iso> [timeout]} timeout=${2:-900}
	local work accel ovmf log report
	for c in qemu-system-x86_64 xorriso; do
		command -v "$c" >/dev/null || { echo "$c ontbreekt" >&2; exit 1; }
	done

	work=$(mktemp -d)
	log=${LOG:-$work/serial.log}
	report=${REPORT:-$work/report.log}
	xorriso -osirrox on -indev "$iso" -extract /live/vmlinuz "$work/vmlinuz" -extract /live/initrd.img "$work/initrd.img" >/dev/null 2>&1

	ovmf=""
	for f in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/ovmf/OVMF.fd; do
		[[ -f $f ]] && { ovmf=$f; break; }
	done
	accel="tcg"
	[[ -w /dev/kvm ]] && accel="kvm"
	echo "QEMU met accel=$accel, firmware=${ovmf:-SeaBIOS}, log=$log"

	# shellcheck disable=SC2054
	local args=(
		-machine q35,accel="$accel" -m 4096 -smp 2
		-cdrom "$iso" -kernel "$work/vmlinuz" -initrd "$work/initrd.img"
		-append "boot=live components username=tezcaros hostname=tezcaros console=tty0 console=ttyS0,115200 tezcaros.ci=1 init_on_free=1 slab_nomerge"
		-display none -serial "file:$log" -serial "file:$report" -no-reboot
		-nic user,model=virtio-net-pci
	)
	[[ -n $ovmf ]] && args+=(-drive "if=pflash,format=raw,readonly=on,file=$ovmf")
	[[ $accel == kvm ]] && args+=(-cpu host)

	qemu-system-x86_64 "${args[@]}" &
	local pid=$! waited=0
	while (( waited < timeout )); do
		if grep -q 'TEZCAROS-CI-END' "$report" 2>/dev/null; then break; fi
		kill -0 "$pid" 2>/dev/null || break
		sleep 5; waited=$((waited + 5))
	done
	kill "$pid" 2>/dev/null || true
	wait "$pid" 2>/dev/null || true

	cat "$report" 2>/dev/null || true
	log=$report

	local fails=0
	grep -q 'TEZCAROS-CI-END' "$log" || { echo "FOUT: geen volledig CI rapport binnen ${timeout}s"; tail -n 80 "${LOG:-$work/serial.log}" 2>/dev/null || true; exit 1; }
	# apparmor.service wordt door Debian bewust overgeslagen op een live overlay
	# (ConditionPathExists=!/run/live/overlay/work), daarom niet in deze lijst.
	grep -q 'ConditionResult=no' "$log" && echo "let op: apparmor.service overgeslagen op live overlay (verwacht)"
	for unit in sddm nftables systemd-resolved NetworkManager; do
		grep -q "unit $unit: active" "$log" || { echo "FOUT: $unit niet actief"; fails=$((fails + 1)); }
	done
	grep -q 'nft tezcaros table: loaded' "$log" || { echo "FOUT: firewall regels niet geladen"; fails=$((fails + 1)); }
	grep -q 'apparmor: Yes' "$log" || { echo "FOUT: AppArmor uit"; fails=$((fails + 1)); }
	grep -q '\[PASS\] DNS over TLS strikt' "$log" || { echo "FOUT: DNS over TLS niet strikt"; fails=$((fails + 1)); }
	grep -q 'os: Tezcaros Linux' "$log" || { echo "FOUT: os-release niet Tezcaros"; fails=$((fails + 1)); }
	grep "^lynis hardening_index=" "$log" || echo "let op: geen Lynis index in het rapport"

	if (( fails > 0 )); then echo "Boottest mislukt: $fails fouten"; exit 1; fi
	echo "Boottest geslaagd"
}

main "$@"
