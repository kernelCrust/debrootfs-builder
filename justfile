mod git '.just-modules/git.just'


# # # # # # # # # # # # # # # # # # # # #

# print targets list
@default:
	just -f "{{justfile()}}" --list
# edit itself
@edit:
	exec vim "{{justfile()}}"




# # # # # # # # # # # # # # # # # # # # #
# sync with github repo
@sync:
	pwd
	just git::sync
	#just -f justfiles/git.just -d . sync
	>&2 echo '<-- ({{recipe_name()}})'
