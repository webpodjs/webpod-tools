# @webpodjs/sqlite-wasm

webpod's host mode runs node:sqlite and better-sqlite3 on one wasm build of SQLite (webpod's
`packages/host-exec/src/sqlite-wasm.js`, which implements its imports: emscripten's syscalls on the process's files).
The official one (@sqlite.org/sqlite-wasm's `sqlite3.wasm`) has not got several of better-sqlite3's compile options;
this directory builds the same file with them, as `@webpodjs/sqlite-wasm`:

```sh
scripts/sqlite-wasm/build.sh 3.54.1-wp.1 out   # out/webpodjs-sqlite-wasm-3.54.1-wp.1.tgz, SHA256SUMS, build-info.json
```

- The options: `SQLITE_ENABLE_FTS3`, `SQLITE_ENABLE_FTS3_PARENTHESIS`, `SQLITE_ENABLE_FTS4`, `SQLITE_ENABLE_GEOPOLY`,
  `SQLITE_ENABLE_STAT4`, `SQLITE_SOUNDEX` and `SQLITE_ENABLE_UPDATE_DELETE_LIMIT`, defined in a `sqlite3.c` that includes the
  amalgamation (ext/wasm takes `sqlite3.c=<file>`), over ext/wasm's own (FTS5, RTREE, JSON, math functions, ...).
  better-sqlite3's other options are behaviour (`SQLITE_DQS=0`, foreign keys on, its cache size, ...): host mode sets
  them per connection, for better-sqlite3's connections only (node:sqlite has node's).
- The source is SQLite's canonical source zip of the release (sha256 pinned in `build.sh`): its amalgamation is made
  with `-DSQLITE_ENABLE_UPDATE_DELETE_LIMIT`, which the parser is generated with (an amalgamation from sqlite.org's
  downloads has not got the `LIMIT` clauses). Nothing else of it changes, but ext/wasm's wasm-opt call: `--all-features`
  takes binaryen's compact import section too, which engines do not read yet (`--disable-compact-imports`).
- The toolchain: the emsdk version `build.sh` names for the release (emscripten's imports are what sqlite-wasm.js
  implements: a newer emsdk can add one, `__syscall_geteuid32` in 6.0), `emcc_opt=-Oz` as SQLite's release builds,
  wabt's `wasm-strip`, tclsh for the amalgamation.
- It is built twice, from fresh trees: the two must be the same bytes (their sha256 goes into the package's
  `package.json`, `sqlite["sqlite3.wasm"]`, and `SHA256SUMS`).
- Its version is SQLite's with `-wp.<N>`: `3.54.1-wp.1`; a rebuild of the same release (this recipe changed) is
  `-wp.2`. host-exec pins the file by its sha256 (`scripts/build.mjs`, SQLITE_WASM).

`.github/workflows/sqlite-wasm.yml` builds, by hand, a version given or each version `build.sh` has a recipe for that npm
has not got; the tarball is the run's artifact. On main its job `publish` stages it for publishing
(`scripts/stage-publish.sh`), and a maintainer approves it with 2FA (scripts/tools/README.md, Publishing). The first
version of the package is published by hand (`npm publish` of the artifact's tarball), then `scripts/trust.sh
@webpodjs/sqlite-wasm`.
