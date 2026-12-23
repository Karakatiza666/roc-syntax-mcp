// SPDX-FileCopyrightText: 2026 Heorhii Bulakh and subsequent roc-syntax-mcp authors
// SPDX-License-Identifier: MPL-2.0

// BUILD-PROOF, for a plugin that CI cannot validate. There are two reasons,
// and a plugin can have both:
//   - its `compiler` is a fork of Roc rather than a nightly, and CI cannot
//     build a fork;
//   - a language of its corpora `compiles` to Roc modules (a `.boink`
//     template to a `.roc` under `.boink/`). The modules are build output and
//     are not in git, and CI never runs a plugin's tool to write them.
// The author validates the plugin locally with `plugin validate --attest`,
// which writes BUILD-PROOF. CI then runs `plugin validate --offline --proof`,
// which runs no compiler and checks that BUILD-PROOF names the compiler of
// plugin.json and the digest of the files that npm packs, less the build output.
//
// The file records which compiler validated which content, so that CI finds a
// stale validation. It authenticates nobody, because anybody who can push can
// write a matching file.
//
// To remove the feature, delete this file, build_proof.test.ts, the calls in
// src/plugin_cli.ts (the `compiler` check of a fork, the `proof` and
// `compiled` checks, `--attest` and `--proof`), `proofReasons` of
// scripts/nightlies.mjs, the "Verify the build proof" path of
// .github/workflows/publish-plugin.yml and the `proof-plugins` job of
// .github/workflows/ci.yml. The gates keep checking a fork plugin with
// roc_<compiler>/roc (scripts/nightlies.mjs).

import { spawnSync } from "node:child_process";
import * as crypto from "node:crypto";
import * as fs from "node:fs";
import * as path from "node:path";
import { isCompiledOutput, type SourceLanguage } from "./scopes.ts";

export const PROOF_FILE = "BUILD-PROOF";

/** The result of one check, as `plugin validate` prints it. */
type Check = { name: string; status: "ok" | "fail"; detail?: string };

/**
 * Whether a `compiler` names a fork build, `<branch>-<40-hex commit>`, the form
 * of a package's `.roc-version`. The gates decide with `isFork` of
 * scripts/nightlies.mjs, so keep the two equal.
 */
export const isFork = (compiler?: string): compiler is string =>
  /^(?!nightly-)[\w.-]+-[0-9a-f]{40}$/.test(compiler ?? "");

/** The detail of the `compiler` check for a fork, or null for a nightly. */
export function forkNote(compiler?: string): string | null {
  if (!isFork(compiler)) return null;
  return (
    `the fork ${compiler}, which CI cannot download. The gates run roc_${compiler}/roc at the repo root, ` +
    `and CI checks the ${PROOF_FILE} that \`validate --attest\` writes`
  );
}

type Manifest = { compiler?: string; corpora?: { languages?: SourceLanguage[] }[] };

const manifestOf = (dir: string): Manifest => JSON.parse(fs.readFileSync(path.join(dir, "plugin.json"), "utf-8"));

/** The languages of every corpus that compile to Roc modules. */
export const compiledLanguages = (m: Manifest): SourceLanguage[] =>
  (m.corpora ?? []).flatMap((c) => c.languages ?? []).filter((l) => l.compiles === true);

/**
 * Why CI cannot validate a plugin, one line for each reason; empty when it can.
 * `proofReasons` of scripts/nightlies.mjs picks the CI path, so keep the two equal.
 */
export function proofReasons(m: Manifest): string[] {
  const out: string[] = [];
  if (isFork(m.compiler)) out.push(`its compiler is the fork ${m.compiler}, which CI cannot download`);
  const exts = [...new Set(compiledLanguages(m).map((l) => l.extension))];
  if (exts.length > 0) out.push(`its ${exts.join(", ")} files compile to Roc modules that are not in git`);
  return out;
}

/** Every file under `files` of package.json, plus package.json, relative to `dir`, in path order. */
function packedFiles(dir: string): string[] {
  const files: unknown = JSON.parse(fs.readFileSync(path.join(dir, "package.json"), "utf-8")).files;
  if (!Array.isArray(files)) throw new Error("package.json has no files list, so nothing defines what is published");
  const packed = new Set(["package.json"]);
  const walk = (rel: string): void => {
    const abs = path.join(dir, rel);
    if (!fs.existsSync(abs)) return;
    if (fs.statSync(abs).isDirectory()) for (const name of fs.readdirSync(abs)) walk(path.posix.join(rel, name));
    else packed.add(rel);
  };
  for (const f of files) walk(String(f).replace(/^\.\//, "").replace(/\/+$/, ""));
  packed.delete(PROOF_FILE);
  return [...packed].sort();
}

const sha = (data: string | Buffer) => crypto.createHash("sha256").update(data).digest("hex");

/** The sha256 of `files`: one `<sha256 of its content>  <path>` line each, so a rename changes it too. */
const digestOf = (dir: string, files: readonly string[]): string =>
  `sha256:${sha(files.map((rel) => `${sha(fs.readFileSync(path.join(dir, rel)))}  ${rel}\n`).join(""))}`;

/**
 * Which of `files` (relative to `dir`) git ignores. A CI checkout has none of
 * them, such as the `.boink/` staging directory that `boink check` leaves. An
 * empty set outside a git work tree, or with no git.
 */
function gitIgnored(dir: string, files: readonly string[]): Set<string> {
  if (files.length === 0) return new Set();
  const run = spawnSync("git", ["check-ignore", "--stdin"], { cwd: dir, input: ["package.json", ...files].join("\n"), encoding: "utf-8" });
  // 0: some are ignored, 1: none is, 128: not a work tree.
  if (run.error || run.status !== 0) return new Set();
  const ignored = new Set(run.stdout.split("\n").filter(Boolean));
  // An ignored package.json means the plugin itself is in an ignored directory
  // (a scratch copy), where every file would count as ignored.
  return ignored.has("package.json") ? new Set() : ignored;
}

/**
 * The packed files, split into the content and the build output of a compiled
 * language. Other files that git ignores are in neither, so a leftover of a
 * local tool does not change the digest.
 */
function split(dir: string): { content: string[]; output: string[] } {
  const languages = compiledLanguages(manifestOf(dir));
  const content: string[] = [];
  const output: string[] = [];
  const rest: string[] = [];
  for (const rel of packedFiles(dir)) {
    if (!isCompiledOutput(rel, languages, dir)) rest.push(rel);
    // A stage also holds caches and binaries, which no compiler check read.
    else if (rel.endsWith(".roc") || rel.endsWith(".roc.map")) output.push(rel);
  }
  const ignored = gitIgnored(dir, rest);
  for (const rel of rest) if (!ignored.has(rel)) content.push(rel);
  return { content, output };
}

/**
 * The sha256 over the files that npm packs: package.json and everything under
 * the `files` list of package.json, minus BUILD-PROOF, the modules that a
 * compiled language writes, and the files that git ignores. A CI checkout has
 * none of these, so the digest is the same there as on the author's machine.
 */
export function contentDigest(dir: string): string {
  return digestOf(dir, split(dir).content);
}

const compilerOf = (dir: string): string => manifestOf(dir).compiler ?? "none";

/**
 * Writes BUILD-PROOF when every check of a `validate` run is ok. A `skip`
 * blocks it, because a skipped check did not run. The `roc_check` gate of a
 * package plugin is ok with nothing to run, because a package has no scaffold.
 */
export function attest(dir: string, checks: readonly { name: string; status: string }[]): Check {
  const notOk = checks.filter((c) => c.status !== "ok").map((c) => c.name);
  if (notOk.length > 0) {
    return { name: "attest", status: "fail", detail: `no ${PROOF_FILE}, because these checks are not ok: ${notOk.join(", ")}` };
  }
  const { content, output } = split(dir);
  const digest = digestOf(dir, content);
  const date = new Date().toISOString().slice(0, 10);
  // The build output that was checked, for a reader. CI has no output to compare it with.
  const built = output.length > 0 ? `output   ${digestOf(dir, output)} (${output.length} files)\n` : "";
  fs.writeFileSync(path.join(dir, PROOF_FILE), `compiler ${compilerOf(dir)}\ndigest   ${digest}\n${built}date     ${date}\n`);
  return { name: "attest", status: "ok", detail: `wrote ${PROOF_FILE}: ${digest}` };
}

/** Compares BUILD-PROOF with the compiler of plugin.json and the digest of the files. Runs no compiler. */
export function proofCheck(dir: string): Check {
  try {
    const compiler = compilerOf(dir);
    const file = path.join(dir, PROOF_FILE);
    const proof = fs.existsSync(file) ? fs.readFileSync(file, "utf-8") : "";
    const field = (key: string) => proof.match(new RegExp(`^${key}\\s+(\\S+)`, "m"))?.[1];
    if (field("compiler") === compiler && field("digest") === contentDigest(dir)) {
      return { name: "proof", status: "ok", detail: `validated with ${compiler} on ${field("date")}, and unchanged since` };
    }
    return {
      name: "proof",
      status: "fail",
      detail: `the plugin changed since it was validated; run \`plugin validate --attest\` locally with ${compiler}`,
    };
  } catch (err) {
    return { name: "proof", status: "fail", detail: err instanceof Error ? err.message : String(err) };
  }
}
