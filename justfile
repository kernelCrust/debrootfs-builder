export INITRD := './work-dir/initrd.img'

# # # # # # # # # # # # # # # # # # # # #
mod git '.just-modules/git.just'
mod kvm '.just-modules/kvm.just'


# # # # # # # # # # # # # # # # # # # # #
# print targets list
@default:
	just -f "{{justfile()}}" --list --list-submodules
# edit itself
@edit:
	exec vim "{{justfile()}}"


