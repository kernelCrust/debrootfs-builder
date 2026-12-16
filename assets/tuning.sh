#!/bin/sh
set -eu

# # # # # # # # # # # # # # # # # # # # # # # #
BUSYBOX="/bin/busybox"

if [ -x "$BUSYBOX" ]; then
    "$BUSYBOX" --list-full | while IFS= read -r app; do
        name="${app##*/}"

        if [ -e "/usr/bin/$name" ] || [ -L "/usr/bin/$name" ] || \
           [ -e "/usr/sbin/$name" ] || [ -L "/usr/sbin/$name" ]; then
            continue
        fi

        case "$app" in
            *sbin/*) target="/usr/sbin/$name" ;;
            *)       target="/usr/bin/$name" ;;
        esac

        ln -s "$BUSYBOX" "$target"
    done
fi

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
chown -R 0:0 /tmp/rootfs-overlay
find /tmp/rootfs-overlay -type f -exec chmod 0644 {} +

chown -R 0:0 /tmp/modroot
find /tmp/modroot -type f -exec chmod 0644 {} +
mkdir -vp /tmp/rootfs-overlay/usr/
mv -v /tmp/modroot/lib /tmp/rootfs-overlay/usr/

cp -v -a /tmp/rootfs-overlay/. /
depmod -a "$KERNEL_VER"

# # # # # # # # # # # # # # # # # # # # # # # #

chmod u+x /init
chmod +x /opt/interactive-ls/ils
chmod +x /opt/lsdev
chmod +x /opt/net/net-up
chmod +x /opt/net/net-up.d/hook
chmod +x /opt/net/check-net

ln -svf /opt/net/net-up.service /etc/systemd/system/bbnet@.service
systemctl enable bbnet@ens3

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
# 1. Для обычной консоли (tty1)
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat << 'EOF' > /etc/systemd/system/getty@tty1.service.d/autologin.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear %I $TERM
EOF

# 2. Для serial-консоли QEMU (ttyS0)
mkdir -p /etc/systemd/system/serial-getty@ttyS0.service.d
cat << 'EOF' > /etc/systemd/system/serial-getty@ttyS0.service.d/autologin.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --keep-baud 115200,57600,38400,9600 %I $TERM
EOF

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
useradd -m -s /bin/bash -G sudo ruler
useradd -m -s /bin/bash podrunner

