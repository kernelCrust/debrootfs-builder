mod git '.just-modules/git.just'


# # # # # # # # # # # # # # # # # # # # #
# print targets list
@default:
	just -f "{{justfile()}}" --list
	just -f "{{justfile()}}" --list-submodules
# edit itself
@edit:
	exec vim "{{justfile()}}"


