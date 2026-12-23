#!/bin/bash
# Manages the patches in patches/ that my-dev builds with. See MY-DEV.md.
#
# Every patch is relative to the Trio repo root, including patches to submodules
# (their paths start with e.g. OmnipodKit/). Patches apply in filename order.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"

usage() {
    cat <<'USAGE'
Usage: scripts/my-dev-patches.sh <command>

  check                Test that the patches apply to this checkout. Changes nothing.
  apply [patch ...]    Apply all patches (or only the ones given) to a clean checkout.
  unapply [--force]    Take the patches back out. --force also discards any other
                       changes in the files the patches touch (e.g. Xcode's edits
                       to .xcstrings files).
  export <file> <repo dir> <base> [<head>]
                       Write patches/<file> from <base>..<head> in <repo dir>
                       ("." for Trio, or a submodule such as OmnipodKit).
                       Without <head>, uses the working tree, new files included.
  verify [<dev ref>]   Fail if the commits on this branch differ from dev by more
                       than the my-dev scaffolding. Default: upstream/dev.
USAGE
}

die() { echo "error: $*" >&2; exit 1; }

all_patches() {
    shopt -s nullglob
    PATCHES=(patches/*.patch)
    shopt -u nullglob
    [ ${#PATCHES[@]} -gt 0 ] || die "no .patch files in patches/"
}

# Repos the patches touch: "." and/or submodule paths.
patched_files() {
    git apply --numstat -z "${PATCHES[@]}" | tr '\0' '\n' | cut -f3-
}

submodule_of() {
    local path
    while read -r path; do
        case "$1" in "$path"/*) echo "$path"; return ;; esac
    done < <(git config -f .gitmodules --get-regexp '\.path$' | cut -d' ' -f2-)
    echo .
}

patched_repos() {
    local file
    patched_files | while IFS= read -r file; do submodule_of "$file"; done | sort -u
}

require_clean() {
    local repo pin
    for repo in $(patched_repos); do
        if [ "$repo" != . ]; then
            [ -e "$repo/.git" ] || die "$repo isn't checked out. Run: git submodule update --init --recursive"
            pin="$(git rev-parse "HEAD:$repo")"
            [ "$(git -C "$repo" rev-parse HEAD)" = "$pin" ] ||
                die "$repo isn't at its pinned commit. Run: git submodule sync --recursive && git submodule update --init --recursive"
        fi
        # Edits to the patches and the tracker themselves are fine, and so are untracked
        # files: git apply refuses by itself if one is in the way.
        [ -z "$(git -C "$repo" status --porcelain --untracked-files=no --ignore-submodules=all -- . \
            ':(top,exclude)patches' ':(top,exclude)MY-DEV.md')" ] ||
            die "$repo has uncommitted changes. Patches only go on a clean checkout (already applied? try: unapply)."
    done
}

cmd_check() {
    all_patches
    require_clean
    git apply --check "${PATCHES[@]}"
    echo "OK, these apply cleanly:"
    printf '  %s\n' "${PATCHES[@]}"
}

cmd_apply() {
    if [ $# -gt 0 ]; then PATCHES=("$@"); else all_patches; fi
    require_clean
    # git apply is all or nothing, so a failure leaves the checkout untouched.
    git apply "${PATCHES[@]}"
    echo "Applied (don't commit the result):"
    printf '  %s\n' "${PATCHES[@]}"
}

cmd_unapply() {
    all_patches
    if [ "${1:-}" != --force ]; then
        git apply -R "${PATCHES[@]}" ||
            die "couldn't reverse the patches. If they are applied and the files were edited since, use: unapply --force"
        echo "Patches removed."
        return
    fi
    patched_files | while IFS= read -r file; do
        repo="$(submodule_of "$file")"
        if [ "$repo" = . ]; then rel="$file"; else rel="${file#"$repo"/}"; fi
        if git -C "$repo" cat-file -e "HEAD:$rel" 2>/dev/null; then
            git -C "$repo" checkout -q HEAD -- "$rel"
        else
            rm -f "$file"
        fi
    done
    echo "Patched files restored to their committed versions."
}

cmd_export() {
    [ $# -ge 3 ] || { usage; exit 1; }
    local name="$1" repo="$2" base="$3" head="${4:-}" prefix="" tree label
    case "$name" in */* | -*) die "<file> is a plain filename inside patches/" ;; *.patch) ;; *) name="$name.patch" ;; esac
    [ "$repo" = . ] || prefix="$repo/"
    base="$(git -C "$repo" rev-parse --verify "$base^{commit}")"
    tmp="$(mktemp -d)" # global, so the EXIT trap can still see it
    trap 'rm -rf "$tmp"' EXIT
    if [ -n "$head" ]; then
        tree="$(git -C "$repo" rev-parse --verify "$head^{commit}")"
        label="$tree ($head)"
    else
        # Snapshot the working tree through a throwaway index, leaving the real one alone.
        tree="$(
            cd "$repo"
            export GIT_INDEX_FILE="$tmp/index"
            git read-tree HEAD
            git add -A
            git write-tree
        )"
        label="working tree"
    fi
    # Pins, .gitmodules and the my-dev scaffolding never belong in a patch.
    git -C "$repo" diff --binary --full-index --no-color --no-ext-diff --ignore-submodules=all \
        --src-prefix="a/$prefix" --dst-prefix="b/$prefix" "$base" "$tree" -- . \
        ':(top,exclude).gitmodules' ':(top,exclude)MY-DEV.md' ':(top,exclude)patches' \
        ':(top,exclude).claude' ':(top,exclude)scripts/my-dev-patches.sh' > "$tmp/diff"
    [ -s "$tmp/diff" ] || die "that range has no changes to export"
    {
        echo "Repo: $([ "$repo" = . ] && echo Trio || echo "$repo")"
        echo "Base: $base"
        echo "Head: $label"
        echo
        cat "$tmp/diff"
    } > "$ROOT/patches/$name"
    echo "Wrote patches/$name"
    git apply --stat "patches/$name"
}

cmd_verify() {
    local dev="${1:-upstream/dev}" base extra
    base="$(git merge-base HEAD "$dev")"
    extra="$(git diff --name-only "$base" HEAD -- . \
        ':(exclude)MY-DEV.md' ':(exclude)patches/*.patch' \
        ':(exclude).claude/skills/sync-my-dev' ':(exclude)scripts/my-dev-patches.sh' \
        ':(exclude)ci_scripts' ':(exclude)docs/XCODE_CLOUD.md' ':(exclude)docs/xcode-cloud-recon.md')"
    [ -z "$extra" ] || die "committed changes that aren't my-dev scaffolding:
$extra"
    echo "OK: HEAD is dev @ $(git rev-parse --short "$base") plus scaffolding only."
}

command="${1:-}"
[ $# -eq 0 ] || shift
case "$command" in
    check | apply | unapply | export | verify) "cmd_$command" "$@" ;;
    *) usage; exit 1 ;;
esac
