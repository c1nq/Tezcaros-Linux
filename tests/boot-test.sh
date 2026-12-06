#!/usr/bin/env bash
#
# boot-test.sh - boots the ISO in QEMU (UEFI), waits until the live session is
# fully up and checks the report that tezcaros-ci-report writes to serial port
# ttyS1 (ttyS0 is the console with a getty). Kernel and initrd are extracted
# from the ISO so we can pass tezcaros.ci=1 without driving the boot menu.
#
# Usage: tests/boot-test.sh path/to/tezcaros-amd64.iso [timeout_seconds]

set -o errexit
set -o nounset
set -o pipefail

main() {
	local iso=${1:?usage: $0 <iso> [timeout]} timeout=${2:-900}
	local work accel ovmf log report
	for c in qemu-system-x86_64 xorriso; do
		command -v "$c" >/dev/null || { echo "$c not found" >&2; exit 1; }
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
	echo "QEMU with accel=$accel, firmware=${ovmf:-SeaBIOS}, log=$log"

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

	local fails=0 p
	grep -q 'TEZCAROS-CI-END' "$log" || { echo "ERROR: no complete CI report within ${timeout}s"; tail -n 80 "${LOG:-$work/serial.log}" 2>/dev/null || true; exit 1; }
	# Debian deliberately skips apparmor.service on a live overlay
	# (ConditionPathExists=!/run/live/overlay/work), so it is not in this list.
	grep -q 'ConditionResult=no' "$log" && echo "note: apparmor.service skipped on the live overlay (expected)"
	for unit in sddm nftables systemd-resolved NetworkManager; do
		grep -q "unit $unit: active" "$log" || { echo "ERROR: $unit not active"; fails=$((fails + 1)); }
	done
	grep -q 'nft tezcaros table: loaded' "$log" || { echo "ERROR: firewall rules not loaded"; fails=$((fails + 1)); }
	grep -q 'apparmor: Yes' "$log" || { echo "ERROR: AppArmor off"; fails=$((fails + 1)); }
	grep -q '\[PASS\] DNS over TLS strict' "$log" || { echo "ERROR: DNS over TLS not strict"; fails=$((fails + 1)); }
	grep -q 'os: Tezcaros Linux' "$log" || { echo "ERROR: os-release is not Tezcaros"; fails=$((fails + 1)); }
	# The installer must work offline: the bootloader packages have to be in the live image
	for p in grub-efi-amd64 grub-efi-amd64-signed shim-signed efibootmgr; do
		grep -q "installer package $p: ii" "$log" || { echo "ERROR: $p not installed in the live image"; fails=$((fails + 1)); }
	done
	grep -q 'resolv.conf: ../run/systemd/resolve/stub-resolv.conf' "$log" || { echo "ERROR: /etc/resolv.conf is not the systemd-resolved stub link"; fails=$((fails + 1)); }
	grep "^lynis hardening_index=" "$log" || echo "note: no Lynis index in the report"

	if (( fails > 0 )); then echo "Boot test failed: $fails errors"; exit 1; fi
	echo "Boot test passed"
}

main "$@"
