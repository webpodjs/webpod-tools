#!/bin/sh
# SQLite's wasm build (ext/wasm's sqlite3.wasm, as @sqlite.org/sqlite-wasm publishes it) with better-sqlite3's features
# on top: FTS3 (with parentheses) and FTS4, GEOPOLY, STAT4, soundex() and UPDATE / DELETE ... LIMIT, as an npm package,
# @webpodjs/sqlite-wasm (sqlite3.wasm). webpod's host mode runs node:sqlite and better-sqlite3 on it
# (packages/host-exec/src/sqlite-wasm.js, which implements its imports: emscripten's syscalls).
#   scripts/sqlite-wasm/build.sh <version> <out dir>
# Writes <out>/webpodjs-sqlite-wasm-<version>.tgz (npm pack's name), <out>/SHA256SUMS and <out>/build-info.json.
# <version>: <SQLite's version>-wp.<N> (3.54.1-wp.1). Needs the emsdk named below active (emcc on PATH), tclsh (the
# amalgamation's build), wabt's wasm-strip, unzip, make, a C compiler, node with npm. Built twice, from fresh trees: the two
# must be the same bytes.
set -eu
version=$1
out=$(mkdir -p "$2" && cd "$2" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
webpod=$(git -C "$here" rev-parse HEAD 2>/dev/null || echo unknown)
# The SQLite release each version is of, its canonical source (the amalgamation is made from it: UPDATE / DELETE ...
# LIMIT is a parser option, which an amalgamation from sqlite.org's downloads has not got) and the emsdk it is built with.
case $version in
  3.54.1-wp.*) sqlite=3540100; year=2026; zip_sha256=387e7f6cad4797b17848c07d453dc6606917bb356a6cfe5a3abafd38c240c71b; emsdk=6.0.13 ;;
  *) echo "no recipe for $version" >&2; exit 2 ;;
esac
emver=$(emcc --version 2>/dev/null | sed -n 's/.*) \([0-9][0-9.]*\) .*/\1/p;q')
[ "$emver" = "$emsdk" ] || { echo "emcc $emver on PATH, this version is built with emsdk $emsdk (emsdk install $emsdk && emsdk activate $emsdk)" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
zip=sqlite-src-$sqlite.zip
for url in "https://sqlite.org/$year/$zip" "https://www2.sqlite.org/$year/$zip" "https://www3.sqlite.org/$year/$zip"; do
  curl -sSfL --retry 3 -o "$work/$zip" "$url" && [ "$(sha256sum "$work/$zip" | cut -d' ' -f1)" = "$zip_sha256" ] && break
  rm -f "$work/$zip"
done
[ -f "$work/$zip" ] || { echo "$zip: no download with sha256 $zip_sha256" >&2; exit 1; }

# better-sqlite3's compile options (its docs/compilation.md) that the official wasm build has not: the build's sqlite3.c
# is a file that defines them and includes the amalgamation (ext/wasm takes sqlite3.c=<file>). The rest of better-sqlite3's
# are behaviour (DQS, foreign keys, cache size...), which host mode sets per connection, as node:sqlite has its own.
OPTIONS="-DSQLITE_ENABLE_FTS3 -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_GEOPOLY -DSQLITE_ENABLE_STAT4 -DSQLITE_SOUNDEX -DSQLITE_ENABLE_UPDATE_DELETE_LIMIT"
build() {
  dir=$work/build$1
  mkdir -p "$dir"
  (cd "$dir" && unzip -q "$work/$zip")
  src=$dir/sqlite-src-$sqlite
  (cd "$src" && ./configure > configure.log 2>&1 && make -j"$(nproc)" sqlite3.c OPTIONS="-DSQLITE_ENABLE_UPDATE_DELETE_LIMIT" > amalgamation.log 2>&1) || { tail -30 "$src/configure.log" "$src/amalgamation.log" >&2; exit 1; }
  mkdir -p "$dir/c"
  { echo "/* @webpodjs/sqlite-wasm: better-sqlite3's features (scripts/sqlite-wasm/build.sh) */"
    for o in $OPTIONS; do echo "#define ${o#-D} 1"; done
    echo "#include \"../sqlite-src-$sqlite/sqlite3.c\""; } > "$dir/c/sqlite3.c"
  cp "$src/sqlite3.h" "$dir/c/"
  # wasm-opt's --all-features takes binaryen's compact import section too, which engines do not read yet
  sed -i 's/"--all-features "/"--all-features --disable-compact-imports "/' "$src/ext/wasm/mkwasmbuilds.c"
  grep -q -- '--disable-compact-imports' "$src/ext/wasm/mkwasmbuilds.c" || { echo "mkwasmbuilds.c: no wasm-opt --all-features to change" >&2; exit 1; }
  (cd "$src/ext/wasm" && make -j"$(nproc)" -e emcc_opt=-Oz sqlite3.c="$dir/c/sqlite3.c" jswasm/sqlite3.wasm > wasm.log 2>&1) || { tail -40 "$src/ext/wasm/wasm.log" >&2; exit 1; }
  cp "$src/ext/wasm/jswasm/sqlite3.wasm" "$work/sqlite3-$1.wasm"
}
build 1
build 2
a=$(sha256sum "$work/sqlite3-1.wasm" | cut -d' ' -f1)
b=$(sha256sum "$work/sqlite3-2.wasm" | cut -d' ' -f1)
[ "$a" = "$b" ] || { echo "not reproducible: $a, then $b" >&2; exit 1; }
src=$work/build1/sqlite-src-$sqlite
sqlite_version=$(sed -n 's/^#define SQLITE_VERSION *"\(.*\)"$/\1/p' "$src/sqlite3.h")
[ "${version%-wp.*}" = "$sqlite_version" ] || { echo "version $version, sqlite3.h says $sqlite_version" >&2; exit 1; }
source_id=$(sed -n 's/^#define SQLITE_SOURCE_ID *"\(.*\)"$/\1/p' "$src/sqlite3.h")
pkg=$work/package
mkdir -p "$pkg"
cp "$work/sqlite3-1.wasm" "$pkg/sqlite3.wasm"
# SQLite is in the public domain: its blessing, the head of sqlite3.c.
sed -n '/^\*\* The author disclaims copyright/,/^\*\*\*\*\*\*/{p;/^\*\*\*\*\*\*/q}' "$src/sqlite3.c" > "$pkg/SQLITE-BLESSING"
node "$here/package.mjs" "$pkg" "$version" "$sqlite_version" "$source_id" "$zip" "$zip_sha256" "$emsdk" "$OPTIONS" "$a" "$webpod"
(cd "$out" && npm pack --silent "$pkg" > /dev/null)
tgz=webpodjs-sqlite-wasm-$version.tgz
(cd "$out" && sha256sum "$tgz" > SHA256SUMS && sha256sum "$pkg/sqlite3.wasm" | sed "s|$pkg/||" >> SHA256SUMS)
node -e 'const [version, sqlite, sourceId, zip, zipSha256, emsdk, options, wasmSha256, webpod] = process.argv.slice(1); console.log(JSON.stringify({ package: "@webpodjs/sqlite-wasm", version, sqlite, sourceId, source: zip, sourceSha256: zipSha256, emsdk, options: options.split(" "), wasmSha256, webpod }, null, 2))' "$version" "$sqlite_version" "$source_id" "$zip" "$zip_sha256" "$emsdk" "$OPTIONS" "$a" "$webpod" > "$out/build-info.json"
echo "$out/$tgz: SQLite $sqlite_version ($zip), emsdk $emsdk, sqlite3.wasm $a"
