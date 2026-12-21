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
			# # # # # # # # # # # # # # # # # # # # # # # #
			# ----- NETWORK -----
			ln -svf /opt/net/net-up.service /etc/systemd/system/bbnet@.service
			#systemctl enable bbnet@ens3
			mkdir -vp /etc/udev/rules.d
cat <<'EOF' > /etc/udev/rules.d/99-z-bbnet.rules
ACTION=="add|move", SUBSYSTEM=="net", KERNEL=="en*|eth*", TAG+="systemd", ENV{SYSTEMD_WANTS}+="bbnet@%k.service"
EOF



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
case "$1" in
	*podman-cuda*)
			MOD_DIR="/lib/modules/${KERNEL_VER}"
			# hide optimized modules set
			mv "$MOD_DIR" "${MOD_DIR}.clean"

			apt-get update
			# headers for compiling NVIDIA
			apt-get install -y "linux-headers-${KERNEL_VER}"
			# NVIDIA & auto-compiling
			apt-get install -y nvidia-driver nvidia-smi libcuda1
			# get NVIDIA compiled mods into optimized modules set
			mkdir -vp "$MOD_DIR" "${MOD_DIR}.clean/updates"
			cp -a "${MOD_DIR}/updates/dkms" "${MOD_DIR}.clean/updates/"
			# cleanup
			apt-get purge -y "linux-headers-*" "linux-image-*"
			apt-get autoremove -y
			rm -rf "$MOD_DIR" /boot/* /var/lib/dkms/nvidia-current/*/build
			# reverting optimized modules set with NVIDIA inside
			mv "${MOD_DIR}.clean" "$MOD_DIR"
		#
		depmod -a "${KERNEL_VER}"

		# Repo: NVIDIA Container Toolkit
		mkdir -p /etc/apt/keyrings
		H="nvidia.github.io"
		P="libnvidia-container"
			curl -fsSL "https://${H}/${P}/gpgkey" \
			  | gpg --dearmor --yes -o /etc/apt/keyrings/nvidia-container-toolkit.gpg

cat <<EOF > /etc/apt/sources.list.d/nvidia-container-toolkit.sources
Types: deb
URIs: https://${H}/${P}/stable/deb/amd64
Suites: /
Signed-By: /etc/apt/keyrings/nvidia-container-toolkit.gpg
EOF
		apt-get update
		apt-get install -y nvidia-container-toolkit

		# 0. UDEV rule for node perm (for rootless access)
cat <<'EOF' > /etc/udev/rules.d/71-nvidia-caps.rules
SUBSYSTEM=="nvidia-caps", KERNEL=="nvidia-cap*", MODE="0666"
EOF

		# 1. Disable cgroups in NVIDIA Container CLI (required for rootless Podman)
		nvidia-ctk config --in-place --set nvidia-container-cli.no-cgroups=true

		# 2. Ensure NVIDIA kernel modules are loaded at boot (including nvidia_uvm for CUDA)
		mkdir -p /etc/modules-load.d
cat <<'EOF' > /etc/modules-load.d/nvidia.conf
nvidia
nvidia_uvm
nvidia_drm
EOF

		# 3. Create systemd unit to enable Persistence Mode and generate CDI spec in /run/cdi
cat <<'EOF' > /etc/systemd/system/nvidia-podman-ready.service
[Unit]
Description=Prepare NVIDIA devices and CDI spec for rootless Podman
After=systemd-modules-load.service systemd-udev-settle.service local-fs.target
Wants=systemd-udev-settle.service

[Service]
Type=oneshot
RemainAfterExit=yes
# Creating all device-nodes NVIDIA (also uvm & nvidia-caps), if not created by udev yet
ExecStartPre=/usr/bin/mkdir -p /run/cdi
ExecStart=/bin/sh -c '/usr/bin/nvidia-modprobe -u -c=0 || true'
ExecStart=/bin/sh -c '/usr/bin/nvidia-smi -pm 1 || true'
ExecStart=/bin/sh -c '[ -d /dev/nvidia-caps ] && chmod 0666 /dev/nvidia-caps/nvidia-cap* || true'
ExecStart=/bin/sh -c '[ -e /dev/nvidia0 ] && /usr/bin/nvidia-ctk cdi generate --output=/run/cdi/nvidia.yaml || true'

[Install]
WantedBy=multi-user.target
EOF

		# 4. Enable the unit at image build time
		systemctl enable nvidia-podman-ready.service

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
# Set strict permissions required by sudo
chmod 0440 /etc/sudoers.d/apt-nopasswd


# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
rm -vf /etc/ssh/ssh_host_*

rm -vf /etc/resolv.conf
ln -vfs /run/resolv.conf /etc/resolv.conf

#rm -vf /vmlinuz*
#rm -vf /initrd.img*

