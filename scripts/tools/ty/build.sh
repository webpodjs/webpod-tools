# ty (scripts/tools/build.sh ty <out>): upstream's tag (astral-sh/ty, whose code is its submodule ruff's: the commit the
# tag's tree has), the lockfile, cargo's release profile (as upstream's release binaries), for wasm32-wasip1-threads
# (std's threads on wasi-threads: its language server's and its checks' threads) with the crt, wasi.patch and crates
# patched for WASI (common/crates).
setup_common_threads
setup_rust_threads
src=$WORK/ty
fetch_git https://github.com/astral-sh/ty 1.3.0 03388ac37ef66100169b4e0cefa78e46aa71efbe "$src"
[ "$(git -C "$src" ls-tree HEAD ruff | awk '{ print $3 }')" = 56e6969d5eb893c8056deea953274a6464874eda ] || die "ty 1.3.0: its ruff is not 56e6969d5eb893c8056deea953274a6464874eda"
fetch_git https://github.com/astral-sh/ruff - 56e6969d5eb893c8056deea953274a6464874eda "$src/ruff"
# ruff_db takes wasm32 for the browser (ty's playground's wasm-bindgen build): on WASI, its system's clock and
# configuration directory are the operating system's again; PYTHONPATH split as on Unix (std has no split_paths there),
# and the poller's modification times (WASI has no file system notifications) taken for writes.
git -C "$src/ruff" apply "$TOOLS/ty/wasi.patch"
(cd "$src/ruff" && $CARGO fetch --locked)
# Crates whose code has no WASI (common/crates/*-wasi.patch, the notes): ignore's directory entries (the walk of a
# project's files) and home directory (the global gitignore), filetime's file times (a panic), same-file's identities
# (a file's device and inode), the home directory of etcetera (the user's configuration) and of dirs (~ in settings'
# paths), which's PATH (a panic: the interpreter on PATH), ctrlc (no platform: it did not build), indicatif (wasm32
# taken for the browser's: it did not build).
vendor_crates "$src/ruff" ignore@0.4.34:484be5657551d7868d67587df967fb4fcbe9d266a761cc855aaa148fda0b3cc7 \
  filetime@0.2.29:5c287a33c7f0a620c38e641e7f60827713987b3c0f26e8ddc9462cc69cf75759 \
  same-file@1.0.6:93fc1dc3aaa9bfed95e02e6eadabb4baf7e3078b0bd1b4d7b6b0b68378900502 \
  etcetera@0.11.0:de48cc4d1c1d97a20fd819def54b890cadde72ed3ad0c614822a0a433361be96 \
  dirs@6.0.0:c3e8aa94d75141228480295a7d0e7feb620b1a5ad9f12bc40be62411e38cce4e \
  which@8.0.6:bae2f2b2b816647a1cab1acc91f5bd20812d53cb344382635ec2181940c8034f \
  ctrlc@3.5.2:e0b1fab2ae45819af2d0731d60f2afe17227ebb1a1538a236da84c93e9a60162 \
  indicatif@0.18.6:9433806cd6b4ec1aba79c021c7e4c58fb4c3b9977c085062e611ac929998fb0c
(cd "$src/ruff" && $CARGO build --frozen --release --target wasm32-wasip1-threads -p ty)
cp "$src/ruff/target/wasm32-wasip1-threads/release/ty.wasm" "$PKG/bin/ty.wasm"
mkdir -p "$PKG/licenses"
cp "$src/LICENSE" "$PKG/licenses/"
cp "$src/ruff/crates/ty_vendored/vendor/typeshed/LICENSE" "$PKG/licenses/typeshed-LICENSE"
RUST_NOTICE_PLATFORM=wasm32-wasip1-threads node "$TOOLS/common/rust-notice.mjs" "$src/ruff/crates/ty" "$PKG/licenses/THIRD-PARTY.md"
# The package's complete source: what this fetched (common/toolchain.sh).
source_offer
if [ -n "$NATIVE" ]; then
  (cd "$src/ruff" && $CARGO build --frozen --release -p ty)
  cp "$src/ruff/target/release/ty" "$NATIVE/ty"
fi
