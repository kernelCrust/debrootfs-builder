rootfs := "some-dir"

# edit justfile itself (as default)
dev:
	@vim justfile

# test
test: sub
	@>&2 echo '--> {{recipe_name()}}'
	@>&2 echo '--- {{justfile()}}'
	@#>&2 echo '--- {{justfile_directory()}}'
	@>&2 pwd
	@>&2 echo '<-- {{recipe_name()}}'

sub:
	@>&2 echo 'sub {{rootfs}}'



@git-sync:
	just -f justfiles/git.just -d . sync
	>&2 echo '<-- ({{recipe_name()}})'
