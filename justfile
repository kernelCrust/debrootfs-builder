mod git '.just-modules/git.just'


# # # # # # # # # # # # # # # # # # # # #
# print targets list
@default:
	just -f "{{justfile()}}" --list --list-submodules
# edit itself
@edit:
	exec vim "{{justfile()}}"


