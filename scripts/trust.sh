#!/bin/sh
# Sets up npm's trusted publishing for this repository's packages, once, by a maintainer logged in to npm with 2FA
# (npm login; npm 11.15 or later):
#   scripts/trust.sh [--dry-run] [--otp <code>] [<package>...]
# Each package gets one trusted publisher, GitHub Actions: this repository (TOOLS_REPO, webpodjs/webpod-tools), the
# workflow that builds it and the environment npm, allowed to stage only (--allow-stage-publish: npm stage publish; a
# maintainer still approves each version with 2FA). The packages: @webpodjs/tool-<name> for each scripts/tools/<name>
# (tools.yml), the oxc bindings (oxc-wasip1.yml), @webpodjs/typescript-wasip1 (typescript-wasip1.yml), @webpodjs/sqlite-wasm (sqlite-wasm.yml); with names
# given, those only. One that npm has not got yet (a new tool, published by hand first) or that has a trusted publisher
# already (npm trust list) is skipped. npm asks for 2FA at the first, in the browser (its URL; npm waits for it): the
# page offers to skip it for the next 5 minutes, which covers the rest. Or --otp <code>, given to each call (a code
# from an authenticator app lasts about 30 s: use it for one or two packages at a time).
set -eu
dry=
otp=
while [ $# -gt 0 ]; do
  case $1 in
    --dry-run) dry=--dry-run; shift ;;
    --otp) otp="--otp=$2"; shift 2 ;;
    -*) echo "unknown option $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
here=$(cd "$(dirname "$0")/.." && pwd)
repo=${TOOLS_REPO:-webpodjs/webpod-tools}
npm trust --help > /dev/null 2>&1 || { echo "this npm ($(npm --version)) has no npm trust: npm install -g npm@^11.15.0" >&2; exit 1; }
[ -n "$dry" ] || npm whoami > /dev/null || { echo "npm whoami failed: log in to npm first (npm login)" >&2; exit 1; }

# "<package> <workflow file>" lines
all() {
  for j in "$here"/scripts/tools/*/tool.json; do
    printf '@webpodjs/tool-%s tools.yml\n' "$(basename "$(dirname "$j")")"
  done
  printf '%s oxc-wasip1.yml\n' @webpodjs/oxlint-binding-wasm32-wasi @webpodjs/oxfmt-binding-wasm32-wasi
  printf '%s typescript-wasip1.yml\n' @webpodjs/typescript-wasip1
  printf '%s sqlite-wasm.yml\n' @webpodjs/sqlite-wasm
}
list=$(all)
if [ $# -gt 0 ]; then
  want=
  for p in "$@"; do
    line=$(printf '%s\n' "$list" | awk -v p="$p" '$1 == p')
    [ -n "$line" ] || { echo "$p: not one of this repository's packages" >&2; exit 1; }
    want="$want$line
"
  done
  list=$want
fi

# (the list on fd 3: npm's stdin stays the terminal, where it asks for 2FA and waits for the browser)
while read -r pkg file <&3; do
  [ -n "$pkg" ] || continue
  if [ -z "$(npm view "$pkg" name 2>/dev/null || true)" ]; then
    echo "skip $pkg: not on npm yet (publish its first version by hand, then run this for it)"
    continue
  fi
  if npm trust list "$pkg" 2>/dev/null | grep -qi 'github'; then
    echo "skip $pkg: has a trusted publisher already (npm trust list $pkg)"
    continue
  fi
  # shellcheck disable=SC2086
  npm trust github "$pkg" --repo "$repo" --file "$file" --env npm --allow-stage-publish --yes $dry $otp
  echo "ok   $pkg: $repo $file (environment npm), stage only"
  sleep 2
done 3<<EOF
$list
EOF
