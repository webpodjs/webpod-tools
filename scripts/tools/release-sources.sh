#!/bin/sh
# Releases tool packages' sources (scripts/tools/README.md, Releasing): for each
# <dir>/webpodjs-tool-<tool>-<version>-source.tar (scripts/tools/build.sh's <out>/sources/), the GitHub release
# <tool>-<version> of this repository (TOOLS_REPO, webpodjs/webpod-tools), which the package's webpod.source names:
#   scripts/tools/release-sources.sh [--dry-run] [--skip-released] <source.tar>...
# Its assets: the tar, its SHA256SUMS and its SOURCES.md, which is also the release's notes; its tag is at the commit
# that SOURCES.md says the package was built at (else TARGET, default main). A release that is there already is left
# as it is when its SHA256SUMS is this tar's, else it stops: a version's source is never replaced (with --skip-released,
# what tools.yml passes on main, a release that is there is left as it is whatever its tar: the same version built
# again at a later commit, its source released by the first build, staged and waiting for approval). Needs gh, logged in
# (or GH_TOKEN) with write access to the repository.
set -eu
dry=
skip=
while [ $# -gt 0 ]; do
  case $1 in
    --dry-run) dry=1; shift ;;
    --skip-released) skip=1; shift ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] || { echo "usage: $0 [--dry-run] [--skip-released] <source.tar>..." >&2; exit 2; }
repo=${TOOLS_REPO:-webpodjs/webpod-tools}
sha() { { sha256sum "$1" 2>/dev/null || shasum -a 256 "$1"; } | cut -d' ' -f1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for tar in "$@"; do
  f=$(basename "$tar")
  n=${f%.tar}
  case $n in webpodjs-tool-*-source) ;; *) echo "$f: not a webpodjs-tool-<tool>-<version>-source.tar" >&2; exit 1 ;; esac
  tag=${n#webpodjs-tool-}
  tag=${tag%-source}
  printf '%s\n' "$tag" | grep -Eq '^[a-z0-9][a-z0-9.-]*-[0-9]+\.[0-9]+\.[0-9]+-wp\.[0-9]+$' || { echo "$f: not a tool package's version: $tag" >&2; exit 1; }
  d=$work/$tag
  mkdir -p "$d"
  tar -xOf "$tar" "$n/SOURCES.md" > "$d/SOURCES.md" || { echo "$f: no $n/SOURCES.md" >&2; exit 1; }
  (cd "$(dirname "$tar")" && printf '%s  %s\n' "$(sha "$f")" "$f") > "$d/SHA256SUMS"
  if gh release view "$tag" -R "$repo" > /dev/null 2>&1; then
    if [ -n "$skip" ]; then
      echo "skip $tag: released already"
      continue
    fi
    gh release download "$tag" -R "$repo" -p SHA256SUMS -O "$d/SHA256SUMS.released" --clobber 2> /dev/null || : > "$d/SHA256SUMS.released"
    cmp -s "$d/SHA256SUMS" "$d/SHA256SUMS.released" || { echo "$tag: released already, with another source ($repo)" >&2; exit 1; }
    echo "skip $tag: released already, this source"
    continue
  fi
  commit=$(sed -n 's/.* at commit \([0-9a-f]\{40\}\)\(-dirty\)\{0,1\}\.$/\1\2/p' "$d/SOURCES.md" | head -1)
  case $commit in *-dirty) echo "$tag: built from a tree that was not committed ($commit)" >&2; exit 1 ;; esac
  [ -n "$commit" ] && gh api "repos/$repo/commits/$commit" > /dev/null 2>&1 || commit=${TARGET:-main}
  tool=${tag%%-[0-9]*}
  name=@webpodjs/tool-$tool@${tag#"$tool"-}
  if [ -n "$dry" ]; then
    echo "would release $tag ($name's source) at $commit: $f, SHA256SUMS, SOURCES.md"
    continue
  fi
  gh release create "$tag" "$tar" "$d/SHA256SUMS" "$d/SOURCES.md" -R "$repo" --target "$commit" --latest=false \
    --title "Sources of $name" --notes-file "$d/SOURCES.md"
done
