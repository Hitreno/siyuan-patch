#!/usr/bin/env bash
set -euo pipefail

stable='^v(0|[1-9][0-9]*)[.](0|[1-9][0-9]*)[.](0|[1-9][0-9]*)$'
valid_release() {
  jq -er --arg regex "$stable" 'select(.draft == false and .prerelease == false) | .tag_name | select(test($regex))'
}
upstream=siyuan-note/siyuan
patch_repo=demoshang/siyuan-patch
if [[ -n "$REQUESTED_VERSION" ]]; then
  version=$REQUESTED_VERSION
  [[ $version =~ $stable ]] || { echo 'Expected a stable version like v3.8.12' >&2; exit 1; }
else
  official_latest=$(gh api "repos/$upstream/releases/latest" | valid_release)
  patch_latest=$(gh api "repos/$patch_repo/releases/latest" | valid_release)
  version=$(printf '%s\n' "$official_latest" "$patch_latest" | sort -V | head -n1)
fi

for repo in "$upstream" "$patch_repo"; do
  if [[ $(gh api "repos/$repo/releases/tags/$version" | valid_release) != "$version" ]]; then
    echo "No matching stable release for $repo at $version" >&2
    exit 1
  fi
done

list=$(gh api --paginate --slurp "repos/$GITHUB_REPOSITORY/releases?per_page=100")
if jq -e --arg v "$version" 'any(.[][]; .tag_name == ("build-" + $v) and .draft == false)' <<< "$list" >/dev/null; then
  echo "Already published: $version"
  echo 'build=false' >> "$GITHUB_OUTPUT"
  exit 0
fi

commit() {
  local sha
  # GitHub resolves both lightweight and annotated tags to commits.
  sha=$(gh api "repos/$1/commits/$version" --jq .sha)
  [[ $sha =~ ^[a-f0-9]{40}$ ]]
  printf '%s\n' "$sha"
}

siyuan=$(commit "$upstream")
android=$(commit siyuan-note/siyuan-android)
patch=$(commit "$patch_repo")
siyuan_hash=$(gh api -H 'Accept: application/vnd.github.raw+json' "repos/$patch_repo/contents/patches/siyuan.patch?ref=$patch" | sha256sum | cut -d' ' -f1)
android_hash=$(gh api -H 'Accept: application/vnd.github.raw+json' "repos/$patch_repo/contents/patches/siyuan-android.patch?ref=$patch" | sha256sum | cut -d' ' -f1)
lock=.github/si-yuan-sources.json
if jq -e --arg v "$version" 'has($v)' "$lock" >/dev/null; then
  jq -e --arg v "$version" --arg s "$siyuan" --arg a "$android" --arg p "$patch" \
    --arg sh "$siyuan_hash" --arg ah "$android_hash" \
    '.[$v] == {siyuan:$s, "siyuan-android":$a, patch:$p, "siyuan.patch":$sh, "siyuan-android.patch":$ah}' "$lock" >/dev/null || {
    echo "Upstream commits or patch hashes do not match $lock for $version" >&2
    exit 1
  }
fi
image="ghcr.io/$(printf '%s' "$GITHUB_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
{
  printf '%s\n' 'build=true' "version=$version" "siyuan=$siyuan" "android=$android" "patch=$patch" \
    "siyuan_hash=$siyuan_hash" "android_hash=$android_hash" "image=$image"
} >> "$GITHUB_OUTPUT"
printf 'Building %s from SiYuan %s, Android %s and patch %s\n' "$version" "$siyuan" "$android" "$patch"
