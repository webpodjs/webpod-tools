# ruff (scripts/tools/build.sh ruff <out>): upstream's tag, its lockfile, cargo's release profile (as upstream's release
# binaries), for wasm32-wasip1-threads (std's threads on wasi-threads: its language server's and its checks' threads)
# with the crt, wasi.patch and crates patched for WASI (common/crates).
setup_common_threads
setup_rust_threads
src=$WORK/ruff
fetch_git https://github.com/astral-sh/ruff 0.17.6 a7ba68b4919e56b6af949a42b2da38fe4eec67a9 "$src"
# ruff's code takes wasm32 for the browser (its playground's wasm-bindgen build): on WASI, its system, file walks and
# rayon are the operating system's again.
git -C "$src" apply "$TOOLS/ruff/wasi.patch"
(cd "$src" && $CARGO fetch --locked)
# Crates whose code has no WASI (common/crates/*-wasi.patch, the notes): ignore's directory entries (its parallel walk)
# and home directory (the global gitignore), filetime's file times (the cache's keys: a panic), the home directory of
# etcetera (the user's configuration) and of dirs (~ in settings' paths).
vendor_crates "$src" ignore@0.4.33:00b69833ed729dc5aa7d19541d96d6cf8e9137194207a04916d658e43168402f \
  filetime@0.2.29:5c287a33c7f0a620c38e641e7f60827713987b3c0f26e8ddc9462cc69cf75759 \
  etcetera@0.11.0:de48cc4d1c1d97a20fd819def54b890cadde72ed3ad0c614822a0a433361be96 \
  dirs@6.0.0:c3e8aa94d75141228480295a7d0e7feb620b1a5ad9f12bc40be62411e38cce4e
(cd "$src" && $CARGO build --frozen --release --target wasm32-wasip1-threads -p ruff)
cp "$src/target/wasm32-wasip1-threads/release/ruff.wasm" "$PKG/bin/ruff.wasm"
mkdir -p "$PKG/licenses"
cp "$src/LICENSE" "$PKG/licenses/"
RUST_NOTICE_PLATFORM=wasm32-wasip1-threads node "$TOOLS/common/rust-notice.mjs" "$src/crates/ruff" "$PKG/licenses/THIRD-PARTY.md"
# The package's complete source: what this fetched (common/toolchain.sh).
source_offer
if [ -n "$NATIVE" ]; then
  (cd "$src" && $CARGO build --frozen --release -p ruff)
  cp "$src/target/release/ruff" "$NATIVE/ruff"
fi
