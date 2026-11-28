#!/bin/sh
set -euo pipefail

COMMON_ARG="-m 16G -kernel /boot/vmlinuz-6.12.107+deb13-amd64 \
-initrd $INITRD -net nic -net user \
"
case "$1" in
    kvm) 
			APPEND=''
			;;
    kvm.ttyS0) 
			APPEND='console=ttyS0'
			;;
    *)  return 1 ;;
esac

set -x
kvm $COMMON_ARG $STORAGE -append "$APPEND"

