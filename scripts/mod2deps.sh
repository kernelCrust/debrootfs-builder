#!/bin/sh
set -eu

while IFS= read -r mod; do

	case "$mod" in
		''|\#*)
			continue
			;;
		*)
			case "$@" in
				*-v*) echo "<-- $mod" >&2 ;;
			esac
			/sbin/modprobe \
				--set-version="$KERNEL_VER" \
				--show-depends "$mod"
			;;
	esac

done | sed 's|insmod /|/|' | awk '!seen[$s0]++'
