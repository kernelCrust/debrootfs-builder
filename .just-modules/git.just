set no-cd := true

# System metadata evaluated once at startup
host := `hostname -s`
user := `id -un`


# edit justfile itself (as default)
@edit:
	vim '{{justfile()}}'

# Full repository sync: stage, commit, pull, and push
@sync: commitall pull push
	pwd
	echo '<-- ({{recipe_name()}})'

# Pull changes from remote
@pull:
    echo '--> PULL from GitHub..'
    git pull

# Push local commits to remote
@push:
    echo '--> PUSH to GitHub..'
    git push

# Commit staged changes if index is not empty
@commitall: addall
    echo '--> COMMIT if differs..'
    if ! git diff --cached --quiet; then \
        git commit \
            -m "sync [{{user}}@{{host}}]" \
            -m "$(git status -s)"; \
    else \
        echo '--- nothing to commit'; \
    fi

# Stage all changes in working tree
@addall:
    echo '--> ADD-ALL..'
    git add .

