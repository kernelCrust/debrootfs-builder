export
-include .ENV
SHELL	:= /bin/bash
.SHELLFLAGS := -o pipefail -c


# -- Working environment --
WORKDIR	:= ./work-dir
MOD_ROOT:= $(WORKDIR)/modroot
MOD_LIST:= assets/modules.list
CACHE	:= $(WORKDIR)/cache
LOGFILE	:= $(WORKDIR)/bootstrap.log
INITRD	:= $(WORKDIR)/initrd.img
SQUASHFS:= $(WORKDIR)/rootfs.sqfs

# -- if not set up inside `.ENV` for using /tmp/some-directory-name
ROOTFS	?= $(WORKDIR)/chrootfs


# --- Base setup ---
SUITE	?= trixie
ARCH	?= amd64
VARIANT	?= minbase
MODE	?= unshare

# --- Tuning ---
PROFILE	:= base
DPKGOPTS:= assets/$(PROFILE).dpkg.cfg
APTOPTS	:= assets/$(PROFILE).apt.conf
PKGS	:= assets/$(PROFILE).pkg.list
INCL_PKG:= $(shell grep -vE '^\s*(#|$$)' $(PKGS))

INCL_PKG:= $(INCL_PKG) $(shell grep -vE '^\s*(#|$$)' assets/extra.pkg.list)


# --- Options ---
MAIN_OPTS:= \
		--architecture=$(ARCH) --mode=$(MODE) --variant=$(VARIANT) \
		--dpkgopt=$(DPKGOPTS) --aptopt=$(APTOPTS) --include="$(INCL_PKG)" \
		--components='main,contrib,non-free,non-free-firmware' \
		--verbose

# --- Caching ---
VARCACHE:= var/cache/apt/archives
CACHE_OPTS:= \
		--skip=essential/unlink \
		--setup-hook="mkdir -p $(CACHE) $(ROOTFS)/$(VARCACHE)" \
		--setup-hook="sync-in $(CACHE) /$(VARCACHE)" \
		--customize-hook="sync-out /$(VARCACHE) $(CACHE)" \
		--customize-hook='chroot "$$1" apt modernize-sources -y' \
		--verbose

# --- Hooks -----
HOOKS_OPTS:= \
		--customize-hook="copy-in assets/rootfs-overlay/ /tmp/" \
		--customize-hook="copy-in $(MOD_ROOT)/ /tmp/" \
		--customize-hook="copy-in assets/tuning.sh /tmp/" \
		--customize-hook='chroot "$$1" chmod u+x /tmp/tuning.sh' \
		--customize-hook='chroot "$$1" /tmp/tuning.sh' \
		--verbose

# --- All-in-one Options -----
ALL_OPTS	:= $(MAIN_OPTS) $(CACHE_OPTS) $(HOOKS_OPTS)


# # # # # # # # # # # # # # # # # # # # # # # #
.PHONY: dev log all initrd squashfs bootstrap clean clean-rootfs clean-workdir generate-modules
# # # # # # # # # # # # # # # # # # # # # # # #
dev:
	@vim Makefile
edit:
	@vim assets/tuning.sh

# # # # # # # # # # # # # # # # # # # # # # # #
all: bootstrap initrd squashfs
	@echo '<-- ($@)' >&2

initrd:
	@# -- work around for saving file in the current user priveleges context
	@rm -vf $(INITRD)
	@{ \
		cd $(ROOTFS) && \
			mmdebstrap --unshare-helper sh -c \
				'find . | cpio -o -V -H newc' | \
					pigz -6; \
	} > $(INITRD)
					@#zstd -T0 -19; \
						#
	@echo '<-- ($@)' >&2
squashfs:
	@rm -vf $(SQUASHFS)
	@{ \
		mmdebstrap --unshare-helper \
			mksquashfs $(ROOTFS) /proc/self/fd/4 \
				-stream \
				-noappend \
				-comp zstd \
				-Xcompression-level 15 \
				-wildcards -e 'var/cache/apt/archives/*' 'var/lib/apt/lists/*'; \
	} > $(SQUASHFS)
	@mksquashfs -fix $(SQUASHFS)
	@echo '<-- ($@)' >&2

bootstrap: clean-rootfs generate-modules
	@mkdir -vp $(CACHE)
	@mmdebstrap --unshare-helper mkdir -vp $(ROOTFS)
	@# -- starting under ViFM on Trixie's mmdebstrap leads to error: 'cat >&10'
	exec 3>&-; \
		mmdebstrap $(ALL_OPTS) $(SUITE) $(ROOTFS)
	@echo '<-- ($@)' >&2

generate-modules:
	@rm -vrf $(MOD_ROOT)
	@just -f justfiles/modules.just -d . generate-modules
	@echo '<-- ($@)' >&2

# # # # # # # # # # # # # # # # # # # # # # # #
clean: clean-rootfs clean-workdir
	@echo '<-- ($@)' >&2
clean-workdir:
	@rm -rf $(WORKDIR)
	@echo '<-- ($@)' >&2
clean-rootfs:
	@ mmdebstrap --unshare-helper \
		rm -rfv "$(ROOTFS)" \
	@echo '<-- ($@)' >&2

# # # # # # # # # # # # # # # # # # # # # # # #
.PHONY: unshare aptlist kvm kvm.ttS0 microvm

unshare:
	@# -- direct call `unshare` seems not to set up valid uid/gid. Or fancy too much
	@mmdebstrap --unshare-helper \
				unshare --fork \
					--mount --mount-proc --pid --ipc --uts \
					--root=$(ROOTFS) \
						/usr/bin/env -i \
							LANG=C \
							LC_ALL=C \
							TERM=linux \
							HOME=/root \
							PATH=/usr/sbin:/usr/bin:/sbin:/bin \
							PS1='(unshare)\w ' \
							/bin/bash -l
	@echo '<-- ($@)' >&2

aptlist:
	@mmdebstrap --unshare-helper \
			/usr/sbin/chroot $(ROOTFS) \
				apt list --installed
	@echo '<-- ($@)' >&2

kvm kvm.ttyS0 microvm:
	@scripts/kvm-runner.sh $@

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #

git-sync:
	@just -f justfiles/git.just -d . sync
	@echo '<-- ($@)' >&2
