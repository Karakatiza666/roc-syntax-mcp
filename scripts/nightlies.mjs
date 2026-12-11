// SPDX-FileCopyrightText: 2026 Heorhii Bulakh and subsequent roc-syntax-mcp authors
// SPDX-License-Identifier: MPL-2.0

// The nightly that a gate checks a program with. Each platform corpus records
// the nightly of its release on the `compiler` line of its UPSTREAM file, and a
// plugin in the `compiler` field of its plugin.json. A program that pins that
// release is checked with that nightly, so a refresh can move the bundled
// nightly before every platform has a release for it.
//
// Usage: node scripts/nightlies.mjs [plugin-dir ...]
//   prints `release|nightly|flags` for each platform release, one per line.
//   `flags` is the plugin's `rocFlags`, space-separated, often empty.
// Usage: node scripts/nightlies.mjs --all
//   prints each nightly that the gates of this repo use, one per line, for CI.
// Usage: node scripts/nightlies.mjs --fork <plugin-dir>
//   prints the fork that the plugin names as its `compiler`, or nothing.
// Usage: node scripts/nightlies.mjs --proof <plugin-dir>
//   prints why CI cannot validate the plugin, one reason per line, or nothing.
//   CI then checks the plugin's BUILD-PROOF instead (src/build_proof.ts).
//
// A plugin can name a build of a Roc fork as its compiler, in the form of a
// package's `.roc-version`: `<branch>-<40-hex commit>`. Nobody publishes such a
// build, so it lives at the repo root as roc_<compiler>/roc, often a symlink.
// Every program of that plugin is checked with the fork, because a program that
// uses the fork's language does not build on any nightly.
//
// A `compiler` can also name a release of roc-lang/roc by its tag, such as
// `0.1.0-RC2`. It is used like a nightly, but it is downloaded from the releases
// of roc-lang/roc and unpacks at the repo root as roc-<target>-<tag>/.

import * as fs from "node:fs";
import * as path from "node:path";

const ROOT = path.join(import.meta.dirname, "..");

/** First `key value` field of an UPSTREAM file. */
const field = (text, key) => text.match(new RegExp(`^${key}\\s+(\\S+)`, "m"))?.[1];

/**
 * The flags that a manifest's `rocFlags` may hold. A gate and the roc_check tool
 * pass them to `roc check` for a program that pins one of the plugin's releases.
 * A manifest is data, so it cannot name any other argument. `ROC_FLAGS_ALLOWED`
 * in src/scopes.ts must hold the same flags.
 */
export const ROC_FLAGS_ALLOWED = ["--specialize=yes"];

/** The allowed `rocFlags` of a manifest, in order, without repeats. */
export const rocFlagsOf = (manifest) =>
  Array.isArray(manifest?.rocFlags) ? [...new Set(manifest.rocFlags.filter((f) => ROC_FLAGS_ALLOWED.includes(f)))] : [];

/**
 * The releases of each platform corpus of this repo, then of each plugin
 * directory in `dirs`, with their nightly and roc flags. The release comes from
 * plugin.json. The nightly is its `compiler` field, else the `compiler` line of
 * UPSTREAM, else null. A directory that names neither a nightly nor a flag adds
 * nothing.
 */
export function releaseNightlies(dirs = []) {
  const platforms = path.join(ROOT, "corpus", "platforms");
  const all = [...fs.readdirSync(platforms).map((d) => path.join(platforms, d)), ...dirs];
  return all.flatMap((dir) => {
    const read = (name) => (fs.existsSync(path.join(dir, name)) ? fs.readFileSync(path.join(dir, name), "utf-8") : "");
    const manifest = JSON.parse(read("plugin.json") || "{}");
    const nightly = manifest.compiler ?? field(read("UPSTREAM"), "compiler") ?? null;
    const flags = rocFlagsOf(manifest);
    if (!nightly && flags.length === 0) return [];
    return (manifest.corpora ?? []).filter((c) => c.release).map((c) => ({ release: c.release, nightly, flags }));
  });
}

/**
 * Whether a `compiler` value names a fork build, `<branch>-<40-hex commit>`,
 * rather than a nightly. `isFork` in src/build_proof.ts must give the same answer.
 */
export const isFork = (compiler) => typeof compiler === "string" && /^(?!nightly-)[\w.-]+-[0-9a-f]{40}$/.test(compiler);

/**
 * Whether a `compiler` value names a release of roc-lang/roc (its tag, such as
 * `0.1.0-RC2` or `0.1.0_RC1`) rather than a nightly or a fork.
 * `isRocRelease` in src/roc_bin.ts must give the same answer.
 */
export const isRelease = (compiler) => typeof compiler === "string" && /^\d+\.\d+\.\d+(?:[-_][\w.]+)?$/.test(compiler);

const EXE = process.platform === "win32" ? "roc.exe" : "roc";

/** Where the gates look for the binary of a fork. */
export const forkPath = (fork) => path.join(ROOT, `roc_${fork}`, EXE);

/**
 * The binary of `compiler`, or null. A nightly is unpacked at the repo root as
 * the refresh skill does, and a release as its archive unpacks. A fork is at
 * `forkPath`.
 */
export function compilerBinary(compiler) {
  if (isFork(compiler)) return fs.existsSync(forkPath(compiler)) ? forkPath(compiler) : null;
  const [prefix, stamp] = isRelease(compiler) ? ["roc-", compiler] : ["roc_nightly-", compiler.replace(/^nightly-/, "")];
  const dir = fs.readdirSync(ROOT).find((d) => d.startsWith(prefix) && d.endsWith(`-${stamp}`));
  const binary = dir && path.join(ROOT, dir, EXE);
  return binary && fs.existsSync(binary) ? binary : null;
}

/** The fork that the plugin in `dir` names as its compiler, or null. */
export function forkOf(dir) {
  try {
    const compiler = JSON.parse(fs.readFileSync(path.join(dir, "plugin.json"), "utf-8")).compiler;
    return isFork(compiler) ? compiler : null;
  } catch {
    return null;
  }
}

/**
 * Why CI cannot validate the plugin in `dir`: a fork compiler, and a language
 * that compiles to Roc modules, which are not in git. Empty when CI can.
 * `proofReasons` in src/build_proof.ts must give the same reasons.
 */
export function proofReasons(dir) {
  let m;
  try {
    m = JSON.parse(fs.readFileSync(path.join(dir, "plugin.json"), "utf-8"));
  } catch {
    return [];
  }
  const out = [];
  if (isFork(m.compiler)) out.push(`its compiler is the fork ${m.compiler}, which CI cannot download`);
  const exts = [...new Set((m.corpora ?? []).flatMap((c) => c.languages ?? []).filter((l) => l.compiles === true).map((l) => l.extension))];
  if (exts.length > 0) out.push(`its ${exts.join(", ")} files compile to Roc modules that are not in git`);
  return out;
}

const PIN = /^\s*roc:\s*"(nightly-[^"]+)"/m;

/** The nightly for a program: its own `roc:` pin, else the nightly of the platform release it pins, else null. */
export function nightlyFor(source, nightlies = releaseNightlies()) {
  const pin = source.match(PIN)?.[1];
  return pin ?? nightlies.find((n) => n.nightly && source.includes(`"${n.release}"`))?.nightly ?? null;
}

/** The roc flags for a program: those of the first plugin release it pins, else none. */
export function flagsFor(source, nightlies = releaseNightlies()) {
  return nightlies.find((n) => source.includes(`"${n.release}"`))?.flags ?? [];
}

/**
 * Every nightly that the gates use with no plugin arguments: the bundled one,
 * the one of each platform release, and each `roc:` pin of a program that the
 * gates check (under corpus/ and eval/).
 */
export function allNightlies() {
  const upstream = fs.readFileSync(path.join(ROOT, "corpus", "language", "UPSTREAM"), "utf-8");
  const pins = ["corpus", "eval"].flatMap((top) =>
    fs
      .readdirSync(path.join(ROOT, top), { recursive: true })
      .filter((f) => f.endsWith(".roc"))
      .map((f) => fs.readFileSync(path.join(ROOT, top, f), "utf-8").match(PIN)?.[1]),
  );
  const all = [field(upstream, "compiler"), ...releaseNightlies().map((n) => n.nightly), ...pins];
  return [...new Set(all.filter(Boolean))].sort();
}

if (process.argv[1] === import.meta.filename) {
  if (process.argv[2] === "--all") console.log(allNightlies().join("\n"));
  else if (process.argv[2] === "--fork") console.log(forkOf(process.argv[3]) ?? "");
  else if (process.argv[2] === "--proof") {
    const reasons = proofReasons(process.argv[3]);
    if (reasons.length > 0) console.log(reasons.join("\n"));
  }
  else for (const n of releaseNightlies(process.argv.slice(2))) console.log(`${n.release}|${n.nightly ?? ""}|${n.flags.join(" ")}`);
}
