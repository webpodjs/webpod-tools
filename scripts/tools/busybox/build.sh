# busybox (scripts/tools/build.sh busybox <out>): the release tarball, its applets in two programs for wasm32-wasip1:
# bin/busybox.wasm (abi wasip1: those that start no process and need no terminal, applets-wasip1.txt) and
# bin/busybox-wasix.wasm (abi wasix-lite: find, xargs, less and vi, applets-wasix.txt, on libwebpod-wasix: posix_spawn,
# the terminal's tcgetattr / tcsetattr and window size, signals). No shell (the pod's sh is the guest's or the host
# shell). wasi.patch: libbb's spawn on posix_spawnp, the x86 SHA assembly and the shells left out; include/ and compat.c:
# what wasi-libc has not got that libbb calls. setjmp / longjmp (libbb's error exits, vi): WebAssembly's exception
# handling (-mllvm -wasm-enable-sjlj, libsetjmp).
here=$TOOLS/busybox
url="https://busybox.net/downloads/busybox-1.37.0.tar.bz2"
sha=3311dff32e746499f4df0d5df04d7eb396382d7e108bb9250e7b519b837043a4
# (the applets of a build: allnoconfig, then each of its list's symbols on; no shell)
configure() {
  make -C "$1" allnoconfig > "$1/config.log" 2>&1 || { cat "$1/config.log"; exit 1; }
  for s in $(grep -v '^#' "$2"); do sed -i "s/^# CONFIG_$s is not set$/CONFIG_$s=y/" "$1/.config"; done
  sed -i 's/^CONFIG_SH_IS_ASH=y$/# CONFIG_SH_IS_ASH is not set/; s/^# CONFIG_SH_IS_NONE is not set$/CONFIG_SH_IS_NONE=y/' "$1/.config"
  # (allnoconfig's numbers are 0s, as less's FEATURE_LESS_MAXLINES, which it reads no line past: oldconfig's defaults)
  sed -i '/^CONFIG_[A-Z0-9_]*=0$/d' "$1/.config"
  yes '' | make -C "$1" oldconfig >> "$1/config.log" 2>&1 || { cat "$1/config.log"; exit 1; }
  for s in $(grep -v '^#' "$2"); do grep -q "^CONFIG_$s=y$" "$1/.config" || die "busybox: CONFIG_$s is not in the config ($2)"; done
}
# The applets a configured tree builds: include/applets.h's whose config symbol is on.
applets() {
  sed -n 's/^IF_\([A-Z0-9_]*\)(APPLET[_A-Z]*(\([a-z0-9_]*\),.*/\1 \2/p' "$1/include/applets.h" | while read -r s n; do grep -q "^CONFIG_$s=y$" "$1/.config" && echo "$n"; done | sort -u
}
# build <dir> <applets> <out.wasm> <libraries>
build() {
  unpack "$url" "$sha" busybox-1.37.0.tar.bz2 "$1"
  patch -s -d "$1" -p1 < "$here/wasi.patch"
  configure "$1" "$2"
  # (libwebpod-wasix's declarations in both: libbb includes netdb.h, spawn.h; only the wasix-lite build links it)
  cflags="$WASI_CFLAGS -mllvm -wasm-enable-sjlj -D_GNU_SOURCE -D_WASI_EMULATED_MMAN -I$here/include $WEBPOD_WASIX_CFLAGS $WEBPOD_POSIX_CFLAGS -include $here/include/compat.h -Wno-error"
  $WASI_CC $cflags -c "$here/compat.c" -o "$1/webpod-compat.o"
  # (busybox's trylink: ld's --start-group, which wasm-ld does without; main(argc, argv) is __main_argc_argv on wasm,
  # which nothing but __main_void references, weakly: no archive member is pulled for it by itself)
  make -C "$1" -j"$(nproc)" CC="$WASI_CC" AR="$WASI_AR" HOSTCC=cc SKIP_STRIP=y EXTRA_CFLAGS="$cflags" \
    cmd_busybox__='$(CC) $(CFLAGS) $(CFLAGS_busybox) -o $@ -Wl,--gc-sections -Wl,--undefined=__main_argc_argv -Wl,$(WASM_CRT) -Wl,-z,stack-size=1048576 $(core-y) $(libs-y) $(WASM_LIBS)' \
    WASM_CRT="$CRT_CWD" WASM_LIBS="$1/webpod-compat.o $4 $WEBPOD_POSIX $WASI_LIBS -lsetjmp -lwasi-emulated-mman" busybox_unstripped > "$1/make.log" 2>&1 \
    || { grep -E -A3 "error:" "$1/make.log" | head -60; exit 1; }
  cp "$1/busybox_unstripped" "$3"
}
# (its imports: wasi_snapshot_preview1's alone, or with wasix_32v1's)
imports() { node -e 'const i = WebAssembly.Module.imports(new WebAssembly.Module(require("fs").readFileSync(process.argv[1]))); console.log([...new Set(i.map((x) => x.module))].sort().join(" "))' "$1"; }
build "$WORK/busybox" "$here/applets-wasip1.txt" "$PKG/bin/busybox.wasm" ""
build "$WORK/busybox-wasix" "$here/applets-wasix.txt" "$PKG/bin/busybox-wasix.wasm" "$WEBPOD_WASIX_LIBS"
[ "$(imports "$PKG/bin/busybox.wasm")" = wasi_snapshot_preview1 ] || die "busybox: bin/busybox.wasm imports more than WASI preview 1: $(imports "$PKG/bin/busybox.wasm")"
# (executable, as git's: a wasix-lite program is spawned as it is, by its path)
chmod 755 "$PKG/bin/busybox.wasm" "$PKG/bin/busybox-wasix.wasm"
# The manifest's commands are the two builds' applets.
for b in busybox busybox-wasix; do
  have=$(node -e 'const m = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).webpod.commands; console.log(Object.entries(m).filter(([, c]) => c.wasm === "bin/" + process.argv[2] + ".wasm").map(([n]) => n).sort().join(" "))' "$here/tool.json" "$b")
  want=$(applets "$WORK/$b" | tr '\n' ' ' | sed 's/ $//')
  [ "$have" = "$want" ] || die "busybox: the manifest's $b commands are not the build's applets
  build:    $want
  manifest: $have"
done
mkdir -p "$PKG/licenses"
cp "$WORK/busybox/LICENSE" "$PKG/licenses/LICENSE"
# The package's complete source: what this fetched (common/toolchain.sh).
source_offer
if [ -n "$NATIVE" ]; then
  for b in busybox busybox-wasix; do
    nsrc=$WORK/$b-native
    unpack "$url" "$sha" busybox-1.37.0.tar.bz2 "$nsrc"
    configure "$nsrc" "$here/applets-$( [ $b = busybox ] && echo wasip1 || echo wasix ).txt"
    make -C "$nsrc" -j"$(nproc)" busybox > "$nsrc/make.log" 2>&1 || { tail -40 "$nsrc/make.log"; exit 1; }
  done
  cp "$WORK/busybox-native/busybox" "$NATIVE/busybox"
  cp "$WORK/busybox-wasix-native/busybox" "$NATIVE/busybox-wasix"
  for a in $(applets "$WORK/busybox"); do ln -sf busybox "$NATIVE/$a"; done
  for a in $(applets "$WORK/busybox-wasix"); do ln -sf busybox-wasix "$NATIVE/$a"; done
fi
