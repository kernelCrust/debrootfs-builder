export
-include .ENV
SHELL	:= /bin/bash
.SHELLFLAGS := -o pipefail -c


WORKDIR	:= ./work-dir
CACHE	:= $(WORKDIR)/cache
LOGFILE	:= $(WORKDIR)/bootstrap.log
INITRD	:= $(WORKDIR)/initrd.img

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
VARCACHE:= var/cache/apt/archives
MAIN_OPTS	:= \
		--architecture=$(ARCH) --mode=$(MODE) --variant=$(VARIANT) \
		--dpkgopt=$(DPKGOPTS) --aptopt=$(APTOPTS) --include="$(INCL_PKG)" \
		--skip=essential/unlink \
		--setup-hook="mkdir -p $(CACHE) $(ROOTFS)/$(VARCACHE)" \
		--setup-hook="sync-in $(CACHE) /$(VARCACHE)" \
		--customize-hook="sync-out /$(VARCACHE) $(CACHE)" \
		--verbose
#--skip=check/empty,update 

# --- Hooks -----
APPEND_HOOKS:= \
		--customize-hook="copy-in assets/rootfs-overlay/ /tmp/" \
		--customize-hook='chroot "$$1" chown -R 0:0 /tmp/rootfs-overlay' \
		--customize-hook='chroot "$$1" find /tmp/rootfs-overlay -type f -exec chmod 0644 {} +' \
		--customize-hook='chroot "$$1" cp -v -a /tmp/rootfs-overlay/. /' \
		--customize-hook='chroot "$$1" chmod u+x /init' \
		--verbose


# # # # # # # # # # # # # # # # # # # # # # # #
.PHONY: dev log initrd bootstrap clean clean-rootfs clean-workdir

# # # # # # # # # # # # # # # # # # # # # # # #
dev:
	@vim Makefile
log:
	@less $(WORKDIR)/bootstrap.log
# # # # # # # # # # # # # # # # # # # # # # # #
initrd:
	@$(MAKE) iiiiiiiiii
	@echo '<-- ($@)'
initrd-sub:
	@cd $(ROOTFS) && \
		mmdebstrap --unshare-helper find . \
		| mmdebstrap --unshare-helper cpio -o -V -H newc --owner=0:0 \
		| gzip -9
	@echo '<-- ($@)'

bootstrap: clean-rootfs
	@mkdir -vp $(CACHE)
	@mmdebstrap --unshare-helper mkdir -vp $(ROOTFS)
	#ls -la /proc/self/fd; sleep 9999 #to check busied FDs - leads to error under Trixie
	exec 3>&-; \
		mmdebstrap $(MAIN_OPTS) $(APPEND_HOOKS) $(SUITE) $(ROOTFS)
	@echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
clean: clean-rootfs clean-workdir
	@echo '<-- ($@)'
clean-workdir:
	@rm -rf $(WORKDIR)
	@echo '<-- ($@)'
clean-rootfs:
	@ mmdebstrap --unshare-helper \
		rm -rfv "$(ROOTFS)" \
	@echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
unshare:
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
	@echo '<-- ($@)'
chroot:
	@mmdebstrap --unshare-helper \
			/usr/sbin/chroot $(ROOTFS) \
			/usr/bin/env -i \
				LANG=C \
				LC_ALL=C \
				TERM=linux \
				HOME=/root \
				PATH=/usr/sbin:/usr/bin:/sbin:/bin \
				PS1='(unshare)\w ' \
				/bin/bash -l
	@echo '<-- ($@)'
auto-shell:
	@mmdebstrap --unshare-helper \
			/usr/sbin/chroot $(ROOTFS) \
			/usr/bin/env -i \
				LANG=C \
				LC_ALL=C \
				TERM=linux \
				HOME=/root \
				PATH=/usr/sbin:/usr/bin:/sbin:/bin \
				apt list --installed
	@echo '<-- ($@)'

# # # # # # # # # # # # # # # # # # # # # # # #
kvm kvm.ttyS0:
	@INITRD=./initrd.img scripts/kvm-runner.sh $@

# # # # # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # # # # #
CHECK_GIT_STATUS = git status -s | sed 's/"/|/g'
sync: commitall pull push
pull:
	@git pull
push:
	@echo '--> PUSH to GitHub..'
	@git push
commitall: addall
	@echo '--> COMMIT if STATUS allows..'
	@if [ -n "$(shell $(CHECK_GIT_STATUS))" ]; \
		then \
			git commit -m 'saving'; \
		else \
			echo '--- nothing to commit'; \
	fi
addall:
	@echo '--> ADD-ALL..'
	@git add .
