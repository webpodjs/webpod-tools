#!/bin/sh
# Stages npm tarballs for publishing (npm stage publish: a maintainer then approves each with 2FA, npm stage list
# <package>, npm stage approve <stage id>, which publishes it), for the workflows that build packages other than the
# tool packages (oxc-wasip1.yml, typescript-wasip1.yml, sqlite-wasm.yml; the tool packages' is scripts/tools/publish.sh --stage):
#   scripts/stage-publish.sh [--dry-run] <SHA256SUMS> <tgz>...
# Each tarball's sha256 must be its line in SHA256SUMS (the build's) and its package an @webpodjs/* one; a version npm
# has already is skipped when it is this tarball (its dist.shasum), else it stops; a version staged already is skipped.
# Staging needs the package on npm, with a trusted publisher that allows it (scripts/trust.sh): a new package's first
# version is published by hand (npm publish). In the workflows npm's login is GitHub's OIDC token (trusted publishing),
# which npm stage publish exchanges: no npm token.
set -eu
dry=
[ "${1:-}" = --dry-run ] && { dry=--dry-run; shift; }
[ $# -ge 2 ] || { echo "usage: $0 [--dry-run] <SHA256SUMS> <tgz>..." >&2; exit 2; }
sums=$1
shift
[ -f "$sums" ] || { echo "no $sums" >&2; exit 2; }
sha() { { sha256sum "$1" 2>/dev/null || shasum -a 256 "$1"; } | cut -d' ' -f1; }
sha1() { { sha1sum "$1" 2>/dev/null || shasum -a 1 "$1"; } | cut -d' ' -f1; }
npm stage --help > /dev/null 2>&1 || { echo "this npm ($(npm --version)) has no npm stage" >&2; exit 1; }

# 1. Every tarball first, before anything is staged.
for tgz in "$@"; do
  f=$(basename "$tgz")
  want=$(awk -v f="$f" '$2 == f || $2 == "*" f { print $1 }' "$sums")
  [ -n "$want" ] || { echo "$f: not in $sums" >&2; exit 1; }
  got=$(sha "$tgz")
  [ "$got" = "$want" ] || { echo "$f: sha256 $got, $sums says $want" >&2; exit 1; }
  tar -xzOf "$tgz" package/package.json | node -e '
    const p = JSON.parse(require("fs").readFileSync(0, "utf8")), f = process.argv[1];
    if (!/^@webpodjs\/[a-z0-9][a-z0-9.-]*$/.test(p.name ?? "")) throw new Error(f + ": " + p.name + " is not an @webpodjs/* package");
    if (p.scripts && Object.keys(p.scripts).some((k) => /install|prepare/.test(k))) throw new Error(f + ": has install scripts");
  ' "$f"
  echo "ok   $f  sha256 $got"
done

# 2. Stage every one npm has not got.
staged=
for tgz in "$@"; do
  f=$(basename "$tgz")
  tgz=$(cd "$(dirname "$tgz")" && pwd)/$f
  id=$(tar -xzOf "$tgz" package/package.json | node -e 'const p = JSON.parse(require("fs").readFileSync(0, "utf8")); console.log(p.name + "@" + p.version)')
  name=${id%@*}
  version=${id#"$name"@}
  have=$(npm view "$id" dist.shasum 2>/dev/null || true)
  if [ -n "$have" ]; then
    [ "$have" = "$(sha1 "$tgz")" ] || { echo "$id is on npm already, with another tarball (shasum $have)" >&2; exit 1; }
    echo "skip $id: on npm already, this tarball"
    continue
  fi
  if [ -z "$(npm view "$name" name 2>/dev/null || true)" ]; then
    echo "skip $id: $name is not on npm yet: its first version is published by hand (npm publish), then scripts/trust.sh $name"
    continue
  fi
  # The tag, which npm wants given for a prerelease (-webpod.N) and a version below latest: latest for a version above
  # npm's latest (a prerelease of a newer version included), else backport (an older 7.0.x built after a newer one).
  latest=$(npm view "$name" dist-tags.latest 2>/dev/null || true)
  tag=$(node -e '
    const [v, l] = process.argv.slice(1), p = (s) => { const m = /^(\d+)\.(\d+)\.(\d+)(?:-(.*))?$/.exec(s); return m && [+m[1], +m[2], +m[3], m[4]]; };
    const a = p(v), b = p(l);
    if (!a) throw new Error("not a version: " + v);
    let c = 0;
    if (b) for (let i = 0; i < 3 && !c; i++) c = a[i] - b[i];
    if (b && !c) c = a[3] === b[3] ? 0 : a[3] === undefined ? 1 : b[3] === undefined ? -1 : a[3] > b[3] ? 1 : -1;
    console.log(!b || c > 0 ? "latest" : "backport");
  ' "$version" "$latest")
  log=$(mktemp)
  st=0
  # shellcheck disable=SC2086
  npm stage publish "$tgz" --access public --tag "$tag" $dry 2> "$log" || st=$?
  cat "$log" >&2
  if [ "$st" -ne 0 ]; then
    # (npm stage list needs a maintainer's login, which a workflow has not: npm's refusal says it)
    if grep -qi 'staged' "$log"; then rm -f "$log"; echo "skip $id: staged already"; continue; fi
    rm -f "$log"
    echo "$id: npm stage publish failed (above)" >&2
    exit 1
  fi
  rm -f "$log"
  staged="$staged $id"
done
[ -z "$staged" ] || [ -n "$dry" ] || echo "staged:$staged; a maintainer approves each with 2FA: npm stage list <package>, npm stage approve <stage id>"
