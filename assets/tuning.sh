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
chmod u+x /init						|| true
chmod +x /opt/interactive-ls/ils
chmod +x /opt/lsdev
chmod +x /opt/net/net-up
chmod +x /opt/net/net-up.d/hook
chmod +x /opt/net/check-net

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
case "$1" in
	*systemd*)
			ln -svf /opt/net/net-up.service /etc/systemd/system/bbnet@.service
			systemctl enable bbnet@ens3

			# # # # # # # # # # # # # # # # # # # # # # # #
			# # # # # # # # # # # # # # # # # # # # # # # #
			# 1. For the common cosole (tty1)
			#mkdir -p /etc/systemd/system/getty@tty1.service.d
#cat << 'EOF' > /etc/systemd/system/getty@tty1.service.d/autologin.conf
#[Service]
#ExecStart=
#ExecStart=-/sbin/agetty --autologin root --noclear %I $TERM
#EOF

			# 2. For the serial-console QEMU (ttyS0)
			mkdir -p /etc/systemd/system/serial-getty@ttyS0.service.d
cat << 'EOF' > /etc/systemd/system/serial-getty@ttyS0.service.d/autologin.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --keep-baud 115200,57600,38400,9600 %I $TERM
EOF

			# X. For the fist system boot
			mkdir -p /etc/systemd/system/
cat << 'EOF' > /etc/systemd/system/first-run.service
[Unit]
Description=First runt setup
After=local-fs.target
Wants=local-fs.target
[Service]
Type=oneshot
ExecStart=/bin/sh /root/first-run.sh
[Install]
WantedBy=multi-user.target
EOF
			systemctl enable first-run.service
		;;
esac


case "$1" in
	*base*)
			# # # # # # # # # # # # # # # # # # # # # # # #
			# # # # # # # # # # # # # # # # # # # # # # # #
			# ----- BACKPORTS repo -----
cat << 'EOF' > /etc/apt/sources.list.d/backports.sources
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie-backports
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF
			# -----    FORKY repos -----
cat << 'EOF' > /etc/apt/sources.list.d/forky.sources
Types: deb
URIs: http://deb.debian.org/debian
Suites: forky
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

cat << 'EOF' > /etc/apt/preferences.d/forky-pin
Package: *
Pin: release n=forky
Pin-Priority: 50
EOF
			# ----- just from FORKY repos -----
			apt-get update
			apt-get install -y -t forky just
		;;
esac

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
APT_UPDATER_GROUP="apt-updater"

# Create the dedicated system group if it does not exist
getent group "${APT_UPDATER_GROUP}" >/dev/null || groupadd --system "${APT_UPDATER_GROUP}"
# Add sudoers rule for the group
mkdir -vp /etc/sudoers.d/
cat << EOF > /etc/sudoers.d/apt-nopasswd
# Allow members of ${APT_UPDATER_GROUP} to run routine apt maintenance without password
%${APT_UPDATER_GROUP} ALL=(root) NOPASSWD: /usr/bin/apt update, /usr/bin/apt upgrade, /usr/bin/apt upgrade -y, /usr/bin/apt autoremove, /usr/bin/apt autoremove -y
EOF
# Validate syntax before finalizing the image
#visudo -cf /etc/sudoers.d/apt-nopasswd
# Set strict permissions required by sudo
chmod 0440 /etc/sudoers.d/apt-nopasswd


# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
rm -vf /etc/ssh/ssh_host_*

rm -vf /etc/resolv.conf
ln -vfs /run/resolv.conf /etc/resolv.conf

