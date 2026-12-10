#!/bin/sh
set -euo pipefail

COMMON_ARG="-m 2G -cpu host \
-kernel /boot/vmlinuz-6.12.107+deb13-amd64 \
-initrd $INITRD \
"
RUNNER=kvm

case "$1" in
    kvm) 
			EXTRA_ARG="-nic user,hostfwd=tcp::2222-:22"
			APPEND=''
			;;
    kvm.ttyS0) 
			EXTRA_ARG="-nic user,hostfwd=tcp::2222-:22"
			APPEND='console=ttyS0'
			;;
    microvm) 
			RUNNER=qemu-system-x86_64-microvm
			EXTRA_ARG="-M microvm,rtc=on \
				-bios /usr/share/qemu/qboot.rom \
				-nodefaults -no-user-config \
				-display none -serial mon:stdio \
				"
			APPEND='console=ttyS0'
			;;
    *)  return 1 ;;
esac

set -x
$RUNNER $COMMON_ARG $EXTRA_ARG -append "$APPEND"

