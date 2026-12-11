# webpod-tools

The build recipes of webpod's tool packages, and the complete source of every version published:

| Directory | Packages | Workflow |
|---|---|---|
| [`scripts/tools/`](scripts/tools/README.md) | `@webpodjs/tool-<name>`: git, ripgrep, jq, sqlite, coreutils, busybox, curl, cpython, pyodide, postgres, valkey, php, duckdb, pandoc, built for wasm32-wasip1 from their upstream source | [`tools.yml`](.github/workflows/tools.yml) |
| [`scripts/oxc-wasip1/`](scripts/oxc-wasip1/README.md) | `@webpodjs/oxlint-binding-wasm32-wasi`, `@webpodjs/oxfmt-binding-wasm32-wasi` | [`oxc-wasip1.yml`](.github/workflows/oxc-wasip1.yml) |
| [`scripts/typescript-wasip1/`](scripts/typescript-wasip1/README.md) | `@webpodjs/typescript-wasip1` | [`typescript-wasip1.yml`](.github/workflows/typescript-wasip1.yml) |
| [`scripts/sqlite-wasm/`](scripts/sqlite-wasm/README.md) | `@webpodjs/sqlite-wasm`: SQLite's wasm build with better-sqlite3's features, for host mode's node:sqlite and better-sqlite3 | [`sqlite-wasm.yml`](.github/workflows/sqlite-wasm.yml) |

webpod itself, whose host mode installs and runs these packages, is https://github.com/webpodjs/webpod. Paths in this
repository's documents and comments that are not here (`docs/`, `packages/`, `crates/`, ...) are webpod's.

```sh
scripts/tools/build.sh <tool> <out> [--native]     # <out>/webpodjs-tool-<name>-<version>.tgz, SHA256SUMS, sources/
node scripts/tools/common/test.mjs <tool> <out>    # its test.json: the wasm against the native build (--native)
scripts/oxc-wasip1/build.sh oxlint_vX.Y.Z <out>
scripts/typescript-wasip1/build.sh vX.Y.Z <out>
scripts/sqlite-wasm/build.sh 3.54.1-wp.1 <out>      # needs its emsdk active
```

## Sources

The complete corresponding source of each `@webpodjs/tool-<name>` version is the release
[`<name>-<version>`](https://github.com/webpodjs/webpod-tools/releases) of this repository, which the package's
`webpod.source` and `SOURCES.md` name. Its asset `webpodjs-tool-<name>-<version>-source.tar` holds:

- `upstream/`: the upstream sources the package is built from, as published upstream (release tarballs, or a
  `git archive` of the tag or commit), byte for byte;
- `scripts/tools/`: the recipe of that version (`build.sh`, `common/` and the tool's directory with its patches);
- `SOURCES.md`: what each file is, its SHA-256, the toolchain, and how to rebuild the package from it alone
  (`TOOLS_CACHE=<the tar's directory>/upstream scripts/tools/build.sh <tool> <out>`).

`SHA256SUMS` beside it has the tar's sha256. The build writes the tar (`<out>/sources/`), and
`scripts/tools/release-sources.sh` (or `tools.yml` run by hand with `release`) makes its release before the package
goes to npm. A version's release stays as long as the version is on npm (scripts/tools/README.md, Releasing).

## Publishing

The workflows build on main and stage what npm has not got (`npm stage publish`, through npm's trusted publishing:
no npm token in this repository; `scripts/trust.sh` sets up each package's trusted publisher); a maintainer approves
each staged version with 2FA, which publishes it. See [scripts/tools/README.md](scripts/tools/README.md), Publishing.

## License

The recipes are Apache-2.0 (LICENSE). Each package's license is its upstream's (its `licenses/`); GPL software (git,
php, pandoc, ...) is only ever a package of its own, with its complete corresponding source in its release.
