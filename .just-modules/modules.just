# POSIX sh: -e (exit on error), -u (error on unset var), -c (command string)
set shell := ["sh", "-euc"]

# Clean, copy, decompress, strip kernel modules and run depmod
generate-modules:
    mkdir -vp "$MOD_ROOT"
    echo '--> ({{recipe_name()}}) install..'
    ./scripts/mod2deps.sh < "$MOD_LIST" | xargs -r cp -v --parents -t "$MOD_ROOT"
    find "$MOD_ROOT/lib/modules" -type f -name '*.ko.xz'  -exec xz -d {} +
    find "$MOD_ROOT/lib/modules" -type f -name '*.ko.zst' -exec zstd -d --rm {} +
    find "$MOD_ROOT/lib/modules" -type f -name '*.ko.gz'  -exec gzip -d {} +
    find "$MOD_ROOT/lib/modules" -type f -name '*.ko' -exec strip --strip-unneeded {} +
    echo '<-- ({{recipe_name()}})'

