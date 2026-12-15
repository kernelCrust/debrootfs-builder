set dotenv-load := true
set export
# # # # # # # # # # # # # # # # # # # # #

KERNEL_VER	:= env("KERNEL_VER")
ROOTFS		:= env("ROOTFS")

# -- Working environment --
WORKDIR	:= './work-dir'
CACHE	:= WORKDIR / 'cache'
INITRD	:= WORKDIR / 'initrd.img'
SQUASHFS:= WORKDIR / 'rootfs.sqfs'
MOD_ROOT:= WORKDIR / 'modroot'
MOD_LIST:= 'assets/modules.list'

# --- Base setup ---
SUITE	:= env("SUITE", 'trixie')
ARCH	:= env("ARCH", 'amd64')
VARIANT	:= env("VARIANT", 'minbase')
MODE	:= env("MODE", 'unshare')

# --- Tuning ---
PROFILE	:= env("PROFILE", "base")
DPKGOPTS:= 'assets' / PROFILE + '.dpkg.cfg'
APTOPTS	:= 'assets' / PROFILE + '.apt.conf'
PKGS	:= 'assets' / PROFILE + '.pkg.list'

BASE_PKGS  := shell("grep -vE '^[[:space:]]*(#|$)' $1 | tr '\n' ' '", PKGS)
EXTRA_PKGS := shell("grep -vE '^[[:space:]]*(#|$)' $1 | tr '\n' ' '", "assets/extra.pkg.list")
INCL_PKG   := BASE_PKGS + " " + EXTRA_PKGS


# --- Options ---
MAIN_OPTS:= \
		' --architecture=' + ARCH + ' --mode=' + MODE + ' --variant=' + VARIANT + \
		' --dpkgopt=' + DPKGOPTS + ' --aptopt=' + APTOPTS + ' --include="' + INCL_PKG + '"' + \
		' --components="main,contrib,non-free,non-free-firmware"' + \
		' --verbose'

# --- Caching ---
VARCACHE:= 'var/cache/apt/archives'
CACHE_OPTS:= \
		' --skip=essential/unlink' + \
		' --setup-hook="mkdir -p ' + CACHE +' '+ ROOTFS / VARCACHE +'"' + \
		' --setup-hook="sync-in ' + CACHE +' '+ /VARCACHE + '"' + \
		' --customize-hook="sync-out '  /VARCACHE +' '+ CACHE + '"' + \
		' --customize-hook="chroot \"\$1\" apt modernize-sources -y"' + \
		' --verbose'

# --- Hooks -----
HOOKS_OPTS:= \
		' --customize-hook="copy-in assets/rootfs-overlay/ /tmp/"' + \
		' --customize-hook="copy-in ' + MOD_ROOT / ' /tmp/"' + \
		' --customize-hook="copy-in assets/tuning.sh /tmp/"' + \
		' --customize-hook="chroot \"\$1\" chmod u+x /tmp/tuning.sh"' + \
		' --customize-hook="chroot \"\$1\" /tmp/tuning.sh"' + \
		' --verbose'

# --- All-in-one Options -----
ALL_OPTS	:= MAIN_OPTS + CACHE_OPTS + HOOKS_OPTS


# # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # #
mod git			'.just-modules/git.just'
mod kvm			'.just-modules/kvm.just'
mod unshare		'.just-modules/helper-unshare.just'
mod kmods		'.just-modules/kmods.just'

# # # # # # # # # # # # # # # # # # # # #
# print targets list
@help:
	just -f "{{justfile()}}" --list --list-submodules

# # # # # # # # # # # # # # # # # # # # #
# # # # # # # # # # # # # # # # # # # # #

@initrd:
	rm -vf {{INITRD}}
	{ \
		cd {{ROOTFS}} && \
			mmdebstrap --unshare-helper sh -c \
				'find . | cpio -o -V -H newc' | \
					pigz -6; \
	} > {{INITRD}}
	#				@#zstd -T0 -19; \
	#					#
	echo '<-- ({{recipe_name()}})'

@bootstrap: clean-rootfs _stage-modules
	mkdir -vp {{CACHE}}
	mmdebstrap --unshare-helper mkdir -pv {{ROOTFS}}
	# -- starting under ViFM on Trixie's mmdebstrap leads to error: 'cat >&10'
	exec 3>&-; \
		mmdebstrap {{ALL_OPTS}} {{SUITE}} {{ROOTFS}}
	echo '<-- ({{recipe_name()}})'

@_stage-modules:
	just kmods::stage
	echo '<-- ({{recipe_name()}})'


# # # # # # # # # # # # # # # # # # # # #
# Clean ALL
@clean: clean-rootfs clean-workdir
	echo '<-- ({{recipe_name()}})'

# Clean WokrDir
@clean-workdir:
	rm -rf "${WORKDIR:?}/"
	echo '<-- ({{recipe_name()}})'
# Clean RootFS
@clean-rootfs:
	mmdebstrap --unshare-helper \
		rm -rf "${ROOTFS:?}/" \
	echo '<-- ({{recipe_name()}})'
