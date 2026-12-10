# System metadata evaluated once at startup
host := `hostname -s`
user := `id -un`


# edit justfile itself (as default)
@edit:
	vim '{{justfile()}}'

# Full repository sync: stage, commit, pull, and push
@sync: commitall pull push
    >&2 echo '<-- ({{recipe_name()}})'

# Pull changes from remote
@pull:
    >&2 echo '--> PULL from GitHub..'
    git pull

# Push local commits to remote
@push:
    >&2 echo '--> PUSH to GitHub..'
    git push

# Commit staged changes if index is not empty
@commitall: addall
    #!/usr/bin/env sh
    set -eu
    >&2 echo '--> COMMIT if differs..'
    if ! git diff --cached --quiet; then
        git commit \
            -m "sync [{{user}}@{{host}}]" \
            -m "$(git status -s)"
    else
        >&2 echo '--- nothing to commit'
    fi

# Stage all changes in working tree
@addall:
    >&2 echo '--> ADD-ALL..'
    git add .

