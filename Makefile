export
-include .ENV
SHELL	:= /bin/bash
.SHELLFLAGS := -o pipefail -c


# -- Working environment --
WORKDIR	:= ./work-dir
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

# --- Options ---
MAIN_OPTS	:= \
		--architecture=$(ARCH) --mode=$(MODE) --variant=$(VARIANT) \
		--dpkgopt=$(DPKGOPTS) --aptopt=$(APTOPTS) --include="$(INCL_PKG)" \
		--components='main,contrib,non-free,non-free-firmware' \
		--verbose

# --- Caching ---
VARCACHE:= var/cache/apt/archives
CACHE_OPTS	:= \
		--skip=essential/unlink \
		--setup-hook="mkdir -p $(CACHE) $(ROOTFS)/$(VARCACHE)" \
		--setup-hook="sync-in $(CACHE) /$(VARCACHE)" \
		--customize-hook="sync-out /$(VARCACHE) $(CACHE)" \
		--customize-hook='chroot "$$1" apt modernize-sources -y' \
		--verbose
#--skip=check/empty,update 

# --- Hooks -----
HOOKS_OPTS	:= \
		--customize-hook="copy-in assets/rootfs-overlay/ /tmp/" \
		--customize-hook='chroot "$$1" chown -R 0:0 /tmp/rootfs-overlay' \
		--customize-hook='chroot "$$1" find /tmp/rootfs-overlay -type f -exec chmod 0644 {} +' \
		--customize-hook='chroot "$$1" cp -v -a /tmp/rootfs-overlay/. /' \
		--customize-hook='chroot "$$1" chmod u+x /init' \
		--customize-hook='chroot "$$1" chmod u+x /opt/interactive-ls/ils' \
		--verbose


# --- All-in-one Options -----
ALL_OPTS	:= $(MAIN_OPTS) $(CACHE_OPTS) $(HOOKS_OPTS)


# # # # # # # # # # # # # # # # # # # # # # # #
.PHONY: dev log all initrd squashfs bootstrap clean clean-rootfs clean-workdir

# # # # # # # # # # # # # # # # # # # # # # # #
dev:
	@vim Makefile

# # # # # # # # # # # # # # # # # # # # # # # #
all: bootstrap initrd squashfs
	@echo '<-- ($@)' >&2

initrd:
	@# -- work around for saving file in the current user priveleges context
	@rm -vf $(INITRD)
	@{ \
		cd $(ROOTFS) && \
			mmdebstrap --unshare-helper sh -c \
				'find . | cpio -o -V -H newc' \
					| pigz -6; \
	} > $(INITRD)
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

bootstrap: clean-rootfs
	@mkdir -vp $(CACHE)
	@mmdebstrap --unshare-helper mkdir -vp $(ROOTFS)
	@# -- starting under ViFM on Trixie's mmdebstrap leads to error: 'cat >&10'
	exec 3>&-; \
		mmdebstrap $(ALL_OPTS) $(SUITE) $(ROOTFS)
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
.PHONY: sync pull push commitall addall
HOST:= $(shell hostname -s)
USER:= $(shell id -un)

sync: commitall pull push
	@echo '<-- ($@)' >&2
pull:
	@echo '--> PULL from GitHub..' >&2
	@git pull
push:
	@echo '--> PUSH to GitHub..' >&2
	@git push
commitall: addall
	@echo '--> COMMIT if differs..' >&2
	@if ! git diff --cached --quiet; then \
			git commit \
					-m "sync [$(USER)@$(HOST)]" \
					-m "$$(git status -s)"; \
		else \
			echo '--- nothing to commit' >&2; \
	fi
addall:
	@echo '--> ADD-ALL..' >&2
	@git add .
