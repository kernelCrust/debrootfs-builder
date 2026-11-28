#!/bin/sh
set -euo pipefail

#INITRD=/boot/initrd.img-6.12.107+deb13-amd64
COMMON_ARG="-m 16G -kernel /boot/vmlinuz-6.12.107+deb13-amd64 \
-initrd $INITRD -net nic -net user \
"
#-device virtio-vga-gl \
#-display gtk,gl=on"

#VIRTIO_SCSI="-device virtio-scsi-pci -device scsi-hd,drive=hd0 \
#-drive file=$DISK_IMG,format=raw,if=none,id=hd0"

case "$1" in
    kvm) 
			#STORAGE="$VIRTIO_SCSI"
			APPEND=''
			;;
    kvm.ttyS0) 
			#STORAGE="$VIRTIO_SCSI"
			APPEND='console=ttyS0'
			;;
    *)  return 1 ;;
esac

STORAGE=""
set -x
kvm $COMMON_ARG $STORAGE -append "$APPEND"

