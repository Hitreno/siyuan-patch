#!/usr/bin/env bash
set -euo pipefail

project=$1
want=$2
case "$project" in
  siyuan) allowed='^(app/src/config/entryVisibility/catalog[.]ts|kernel/api/(setting|system)[.]go|kernel/conf/(appearance|sync|system)[.]go|kernel/model/(cloud_service|mount|updater)[.]go)$' ;;
  siyuan-android) allowed='^app/build[.]gradle$' ;;
  *) exit 1 ;;
esac
patch="$PWD/patch-source/patches/$project.patch"
[[ $want =~ ^[a-f0-9]{64}$ && -f $patch && ! -L $patch ]]
printf '%s  %s\n' "$want" "$patch" | shasum -a 256 -c -
# Only existing source files may change. Do not fall back to a three-way merge.
[[ -z $(git -C "$project" apply --summary "$patch") ]]
while IFS= read -r -d '' record; do
  path=${record##*$'\t'}
  if [[ ! $path =~ $allowed ]]; then
    printf 'Unexpected patch path: %q\n' "$path" >&2
    exit 1
  fi
done < <(git -C "$project" apply --numstat -z "$patch")
git -C "$project" apply --check --index --whitespace=error "$patch"
git -C "$project" apply --index --whitespace=error "$patch"
git -C "$project" diff --cached --check
git -C "$project" diff --cached --stat
