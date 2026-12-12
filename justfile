


# # # # # # # # # # # # # # # # # # # # #
# edit justfile itself (as default)
edit:
	@vim justfile




# # # # # # # # # # # # # # # # # # # # #
# sync with github repo
@git-sync:
	just -f justfiles/git.just -d . sync
	>&2 echo '<-- ({{recipe_name()}})'
