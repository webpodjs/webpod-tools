// The package.json and README of @webpodjs/sqlite-wasm (build.sh):
//   node package.mjs <dir> <version> <sqlite version> <source id> <source zip> <its sha256> <emsdk> <options> <wasm sha256> <webpod-tools commit>
import { writeFileSync } from "node:fs";
const [dir, version, sqlite, sourceId, zip, zipSha256, emsdk, options, sha, webpod] = process.argv.slice(2);
const script = "https://github.com/webpodjs/webpod-tools/blob/" + webpod + "/scripts/sqlite-wasm/build.sh";
const opts = options.split(" ");
const pj = {
  name: "@webpodjs/sqlite-wasm",
  version,
  description: "SQLite " + sqlite + "'s wasm build (ext/wasm's sqlite3.wasm) with FTS3, FTS4, GEOPOLY, STAT4, soundex() and UPDATE / DELETE ... LIMIT",
  license: "blessing",
  repository: { type: "git", url: "git+https://github.com/webpodjs/webpod-tools.git", directory: "scripts/sqlite-wasm" },
  files: ["sqlite3.wasm", "SQLITE-BLESSING"],
  exports: { "./package.json": "./package.json", "./sqlite3.wasm": "./sqlite3.wasm" },
  sqlite: { version: sqlite, sourceId, source: "https://sqlite.org/" + zip, sourceSha256: zipSha256, emsdk, options: opts, "sqlite3.wasm": sha },
  webpod: { commit: webpod, script },
  publishConfig: { access: "public" },
};
writeFileSync(dir + "/package.json", JSON.stringify(pj, null, 2) + "\n");
writeFileSync(dir + "/README.md", [
  "# @webpodjs/sqlite-wasm",
  "",
  "SQLite " + sqlite + "'s wasm build: `sqlite3.wasm` of SQLite's `ext/wasm` (the file @sqlite.org/sqlite-wasm publishes, its",
  "C API and emscripten's imports), with these compile options on top, better-sqlite3's that the official build has not:",
  "",
  ...opts.map((o) => "- `" + o + "`"),
  "",
  "- Source: SQLite's canonical source, `" + zip + "` (sha256 " + zipSha256 + "; " + sourceId + "), its amalgamation made",
  "  with `-DSQLITE_ENABLE_UPDATE_DELETE_LIMIT` (a parser option), unmodified otherwise; ext/wasm's build with",
  "  `emcc_opt=-Oz`, emsdk " + emsdk + ", wasm-opt without the compact import section.",
  "- Build: " + script + ", twice from fresh trees to the same bytes (sha256 " + sha + ").",
  "- License: SQLite is in the public domain (SQLITE-BLESSING).",
  "",
  "webpod's host mode runs node:sqlite and better-sqlite3 on it (webpod's packages/host-exec/src/sqlite-wasm.js).",
  "",
].join("\n"));
