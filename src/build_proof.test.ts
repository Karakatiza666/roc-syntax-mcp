// SPDX-FileCopyrightText: 2026 Heorhii Bulakh and subsequent roc-syntax-mcp authors
// SPDX-License-Identifier: MPL-2.0

// Tests for BUILD-PROOF: the digest of the packed files, the proof that
// `validate --attest` writes, and the check that `validate --proof` runs.

import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { attest, contentDigest, forkNote, isFork, proofCheck, proofReasons } from "./build_proof.ts";
import { gatedPrograms, stagedProgram } from "./scopes.ts";
import { compiledCheck, staticChecks } from "./plugin_cli.ts";
// @ts-expect-error a script, with no types
import { isFork as gateIsFork, proofReasons as gateProofReasons } from "../scripts/nightlies.mjs";

const FORK = `reify-${"0123456789abcdef".repeat(3).slice(0, 40)}`;
/** A release that no index holds. The static checks then run without the corpus. */
const RELEASE = `https://github.com/x/y/releases/download/1.0.0/${"Unindexed".padEnd(24, "0")}.tar.zst`;

let tmp: string;
before(() => {
  tmp = fs.mkdtempSync(path.join(os.tmpdir(), "roc-build-proof-"));
});
after(() => {
  fs.rmSync(tmp, { recursive: true, force: true });
});

/** A plugin directory with a fork compiler, a packed topic and an unpacked file. */
function plugin(name: string): string {
  const dir = path.join(tmp, name);
  const files: Record<string, string> = {
    "plugin.json": JSON.stringify({ schema: 1, compiler: FORK, corpora: [{ release: RELEASE, description: "A package." }] }),
    "package.json": JSON.stringify({ name: "@t/proof", version: "1.0.0", files: ["BUILD-PROOF", "plugin.json", "topics"] }),
    "topics/a.roc": "x = 1\n",
    "notes.txt": "not packed",
  };
  for (const [rel, content] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true });
    fs.writeFileSync(path.join(dir, rel), content);
  }
  return dir;
}

test("this module and the gates agree on which compiler is a fork", () => {
  for (const c of [FORK, "reify-c1e6af27a2", "nightly-2026-11-03-34bd006", "nightly-2026-11-03-" + "a".repeat(40), undefined]) {
    assert.equal(isFork(c), gateIsFork(c), String(c));
  }
  assert.equal(forkNote("nightly-2026-11-03-34bd006"), null);
  assert.match(forkNote(FORK)!, /which CI cannot download/);
});

test("validate reports a fork compiler as ok", () => {
  const compiler = staticChecks(plugin("reported")).find((c) => c.name === "compiler");
  assert.equal(compiler?.status, "ok");
  assert.match(compiler!.detail!, new RegExp(`the fork ${FORK}`));
});

test("attest writes nothing unless every check is ok", () => {
  const dir = plugin("refused");
  const result = attest(dir, [{ name: "roc check", status: "ok" }, { name: "roc_check", status: "skip" }]);
  assert.equal(result.status, "fail");
  assert.match(result.detail!, /not ok: roc_check/);
  assert.ok(!fs.existsSync(path.join(dir, "BUILD-PROOF")));
});

test("BUILD-PROOF matches until one byte of a packed file changes", () => {
  const dir = plugin("round-trip");
  assert.match(proofCheck(dir).detail!, new RegExp(`run \`plugin validate --attest\` locally with ${FORK}`));

  assert.equal(attest(dir, [{ name: "roc check", status: "ok" }]).status, "ok");
  assert.match(fs.readFileSync(path.join(dir, "BUILD-PROOF"), "utf-8"), new RegExp(`^compiler ${FORK}\ndigest   sha256:[0-9a-f]{64}\ndate     \\d{4}-\\d\\d-\\d\\d\n$`));
  assert.equal(proofCheck(dir).status, "ok", proofCheck(dir).detail);

  // A file outside `files` is not published, so it does not change the digest.
  const digest = contentDigest(dir);
  fs.writeFileSync(path.join(dir, "notes.txt"), "changed");
  assert.equal(contentDigest(dir), digest);

  fs.writeFileSync(path.join(dir, "topics/a.roc"), "x = 2\n");
  assert.equal(proofCheck(dir).status, "fail");
  assert.match(proofCheck(dir).detail!, /the plugin changed since it was validated/);
  fs.writeFileSync(path.join(dir, "topics/a.roc"), "x = 1\n");
  assert.equal(proofCheck(dir).status, "ok");

  // A renamed file has the same bytes and another path.
  fs.renameSync(path.join(dir, "topics/a.roc"), path.join(dir, "topics/b.roc"));
  assert.notEqual(contentDigest(dir), digest);
  fs.renameSync(path.join(dir, "topics/b.roc"), path.join(dir, "topics/a.roc"));

  // A proof made with another compiler does not count, even over the same files.
  const proof = path.join(dir, "BUILD-PROOF");
  fs.writeFileSync(proof, fs.readFileSync(proof, "utf-8").replace(FORK, "nightly-2026-11-03-34bd006"));
  assert.equal(proofCheck(dir).status, "fail");
});

// -----------------------------------------------------------------------------
// A language that compiles to Roc modules
// -----------------------------------------------------------------------------

const TPL = { extension: ".tpl", fence: "tpl", description: "A template", compiles: true };

/** A plugin on a nightly whose `.tpl` files compile to the `.roc` beside them. */
function templated(name: string, compiler = "nightly-2026-11-03-34bd006"): string {
  const dir = path.join(tmp, name);
  const files: Record<string, string> = {
    "plugin.json": JSON.stringify({ schema: 1, compiler, corpora: [{ release: RELEASE, description: "A platform.", languages: [TPL] }] }),
    "package.json": JSON.stringify({ name: "@t/tpl", version: "1.0.0", files: ["BUILD-PROOF", "plugin.json", "checks"] }),
    "checks/greet/Greet.tpl": "<p>{name}</p>\n",
    "checks/greet/app.roc": "app [main!] {}\n",
    "checks/greet/.gitignore": "Greet.roc\nGreet.roc.map\n",
  };
  for (const [rel, content] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true });
    fs.writeFileSync(path.join(dir, rel), content);
  }
  return dir;
}

test("this module and the gates agree on why CI cannot validate a plugin", () => {
  const cases = [
    { compiler: "nightly-2026-11-03-34bd006", corpora: [{}] },
    { compiler: FORK, corpora: [{}] },
    { compiler: "nightly-2026-11-03-34bd006", corpora: [{ languages: [TPL] }] },
    { compiler: FORK, corpora: [{ languages: [{ ...TPL, compiles: false }] }, { languages: [TPL] }] },
  ];
  const got = cases.map((m) => {
    const dir = fs.mkdtempSync(path.join(tmp, "reasons-"));
    fs.writeFileSync(path.join(dir, "plugin.json"), JSON.stringify(m));
    assert.deepEqual(proofReasons(m), gateProofReasons(dir));
    return proofReasons(m).length;
  });
  assert.deepEqual(got, [0, 1, 1, 2]);
  assert.match(proofReasons(cases[2]).join(), /\.tpl files compile to Roc modules that are not in git/);
});

test("the digest leaves out the build output, so a checkout without it has the same digest", () => {
  const dir = templated("output");
  const clean = contentDigest(dir);
  fs.writeFileSync(path.join(dir, "checks/greet/Greet.roc"), "module []\n");
  fs.writeFileSync(path.join(dir, "checks/greet/Greet.roc.map"), "{}");
  assert.equal(contentDigest(dir), clean);

  assert.equal(attest(dir, [{ name: "roc check", status: "ok" }]).status, "ok");
  const proof = fs.readFileSync(path.join(dir, "BUILD-PROOF"), "utf-8");
  assert.match(proof, /^output   sha256:[0-9a-f]{64} \(2 files\)$/m);
  // CI: the same sources, no output.
  fs.rmSync(path.join(dir, "checks/greet/Greet.roc"));
  fs.rmSync(path.join(dir, "checks/greet/Greet.roc.map"));
  assert.equal(proofCheck(dir).status, "ok", proofCheck(dir).detail);
  // A source is content.
  fs.writeFileSync(path.join(dir, "checks/greet/Greet.tpl"), "<p>{name}!</p>\n");
  assert.equal(proofCheck(dir).status, "fail");
});

test("a file that git ignores, such as a tool's staging directory, does not change the digest", () => {
  const dir = templated("ignored");
  fs.writeFileSync(path.join(dir, "checks/greet/Greet.roc"), "module []\n");
  const git = (...args: string[]) => execFileSync("git", ["-c", "init.defaultBranch=main", ...args], { cwd: dir, stdio: "ignore" });
  git("init", "-q");
  const before = contentDigest(dir);
  fs.mkdirSync(path.join(dir, "checks/greet/.boink/app"), { recursive: true });
  fs.writeFileSync(path.join(dir, "checks/greet/.boink/.gitignore"), "*\n");
  fs.writeFileSync(path.join(dir, "checks/greet/.boink/app/Greet.boink"), "<p>{name}</p>\n");
  assert.equal(contentDigest(dir), before);
  // A file that git does not ignore is content.
  fs.writeFileSync(path.join(dir, "checks/greet/notes.txt"), "x\n");
  assert.notEqual(contentDigest(dir), before);
});

test("validate names the proof, and the compiled row wants each module before the gates", () => {
  const dir = templated("compiled");
  const row = staticChecks(dir).find((c) => c.name === "ci");
  assert.equal(row?.status, "ok");
  assert.match(row!.detail!, /CI checks the BUILD-PROOF .* because its \.tpl files compile/);
  assert.equal(staticChecks(plugin("fork-row")).find((c) => c.name === "ci")?.status, "ok");

  assert.equal(compiledCheck(dir)?.status, "fail");
  assert.match(compiledCheck(dir)!.detail!, /no module for checks\/greet\/Greet\.tpl/);
  fs.writeFileSync(path.join(dir, "checks/greet/Greet.roc"), "module []\n");
  assert.deepEqual(compiledCheck(dir), { name: "compiled", status: "ok", detail: "1 .tpl files, each compiled" });
  assert.equal(compiledCheck(plugin("no-language")), null);

  // Two corpora that declare one language name it once.
  const m = JSON.parse(fs.readFileSync(path.join(dir, "plugin.json"), "utf-8"));
  m.corpora.push({ ...m.corpora[0] });
  fs.writeFileSync(path.join(dir, "plugin.json"), JSON.stringify(m));
  assert.equal(compiledCheck(dir)?.detail, "1 .tpl files, each compiled");
});

test("with stage, the gates read the staged app, and nothing generated is beside the sources", () => {
  const dir = templated("stage");
  const m = JSON.parse(fs.readFileSync(path.join(dir, "plugin.json"), "utf-8"));
  for (const c of m.corpora) for (const l of c.languages ?? []) l.stage = ".boink";
  fs.writeFileSync(path.join(dir, "plugin.json"), JSON.stringify(m));
  const languages = m.corpora[0].languages;
  const app = path.join(dir, "checks/greet/app.roc");
  // A file deeper than the app is compiled into the stage of that app.
  fs.mkdirSync(path.join(dir, "checks/greet/routes/about"), { recursive: true });
  fs.writeFileSync(path.join(dir, "checks/greet/routes/about/Page.tpl"), "<p>About</p>\n");
  assert.equal(stagedProgram(app, languages), app);
  assert.match(compiledCheck(dir)!.detail!, /no module for checks\/greet\/Greet\.tpl, checks\/greet\/routes\/about\/Page\.tpl/);
  // A module beside the template does not count: the gate would not read it.
  fs.writeFileSync(path.join(dir, "checks/greet/Greet.roc"), "module []\n");
  assert.equal(compiledCheck(dir)?.status, "fail");
  fs.rmSync(path.join(dir, "checks/greet/Greet.roc"));

  const clean = contentDigest(dir);
  const stage = path.join(dir, "checks/greet/.boink/app");
  fs.mkdirSync(stage, { recursive: true });
  for (const f of ["app.roc", "Greet.roc", "Greet.roc.map", "cache.bin"]) fs.writeFileSync(path.join(stage, f), "app [main!] {}\n");
  assert.equal(stagedProgram(app, languages), path.join(stage, "app.roc"));
  assert.deepEqual(gatedPrograms(path.join(dir, "checks")).programs, [app]);
  assert.deepEqual(compiledCheck(dir), { name: "compiled", status: "ok", detail: "2 .tpl files, each compiled" });
  // The stage is not content, also with no git to ignore it, and only its modules are output.
  assert.equal(contentDigest(dir), clean);
  assert.equal(attest(dir, [{ name: "roc check", status: "ok" }]).status, "ok");
  assert.match(fs.readFileSync(path.join(dir, "BUILD-PROOF"), "utf-8"), /^output .* \(3 files\)$/m);
});
