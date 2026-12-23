# plugin.json, field by field

The manifest holds only data. It contains no regex, no code and no path that
leaves the plugin directory. Its type is `PluginManifest` in `src/scopes.ts`,
and `fromManifest` is its only constructor. This repo builds its own scopes
through `fromManifest`, from manifests stored beside their corpora. Thus a
plugin goes through the same code that every check in this repo already runs.

## The shape

A plugin is a list of corpora. Each corpus documents one release, a platform or
a package, and all corpora take the same fields.

```json
{
  "schema": 1,
  "maintainer": "niclas-ahden",
  "compiler": "nightly-<date>-<commit>",
  "corpora": [
    {
      "release": "https://github.com/niclas-ahden/joy/releases/download/<tag>/<hash>.tar.zst",
      "description": "...", "purpose": "web apps in the browser",
      "overview": "joy/overview.md", "examples": "joy/examples",
      "scaffold": "joy/scaffold.roc", "sample": "joy/sample.roc",
      "checks": ["joy/topics", "verify"], "topics": [...]
    },
    {
      "release": "https://github.com/niclas-ahden/joy-html/releases/download/<tag>/<hash>.tar.zst",
      "description": "...", "overview": "joy-html/overview.md", "topics": [...]
    }
  ]
}
```

## What the release decides

A `release` is any value that an app header can pin, which is any URL that
`roc deps` fetches. That is an https URL whose file name is the tarball's
content hash.
A GitHub release URL is the usual case, and it gives the most information. The
URL and the release's own header set the values in this table. No manifest field
may repeat them, so no field can disagree with the release contents.

| Read from | GitHub release URL | Any other https URL |
|---|---|---|
| Identity, the package namespace | The repo, `owner/repo` | The host and directory, `host/dir` |
| Default name | The repo name | The last directory. Required as `name` when that directory is not a valid name, such as `1.0.0` |
| Version | The tag | The first 12 characters of the hash. Hashes have no order, so the host reports a different bundle as different, never as older or newer |
| What detection matches | Any tag of that repo | Any bundle under that directory |
| Platform or package | The header keyword in `index.json`, written by `plugin index` | Same |

A local path is not a release, because no other machine can fetch it. To
document code that has no release, bundle it with `roc build --bundle .tar.br`,
host the file at any https URL, and name that URL.

| Kind | `description` | Becomes | Its package loads at |
|---|---|---|---|
| Platform | Required | A scope. Detected from an app header | Not a package |
| Package | Present | A page and topics, but no scope | Tier 1, or tier 3 for a package that this server ships |
| Package | Absent | Signatures only. No page, and nothing in `tools/list` | Same |

The loader refuses `overview`, `examples`, `topics` and `checks` on a package
with no `description`. With no description, nothing lists the package, so
nothing reads those fields. `reference/package-plugin.md` covers packages.

## Top-level fields

| Field | Type | Required | Is |
|---|---|---|---|
| `schema` | positive integer | Yes | The manifest's schema version, `1`. The host reports it when it is older than the host's version, and never refuses it |
| `maintainer` | string | By `validate` | The person who answers for every corpus here. The scope listing prints it unchanged. If it is absent, the listing says that no maintainer is named |
| `compiler` | string | No | The compiler that the corpora were built against: a nightly (`nightly-<date>-<commit>`), a release of roc-lang/roc by its tag (`0.1.0-RC2`, unpacked at the repo root as `roc-<target>-<tag>/`), or a fork (`<branch>-<40-hex commit>`). The host reports it when it differs from the host's nightly, and never refuses it. `validate` checks the programs that pin these releases with it |
| `rocFlags` | array of strings | No | Flags that `roc check` needs for a program that pins one of these releases, such as `"--specialize=yes"` when the pinned nightly crashes without it. Only the flags in `ROC_FLAGS_ALLOWED` (`src/scopes.ts`, today `--specialize=yes` alone): any other value, or a flag named twice, refuses the manifest. The gates of `validate` and the `roc_check` tool pass them. A host older than the field ignores it, and its `roc_check` then runs without them |
| `corpora` | array, not empty | Yes | See below |

## Corpus fields

| Field | Type | Platform | Package | Is |
|---|---|---|---|---|
| `release` | tarball URL | Required | Required | The release that this corpus documents. The host reads it from `index.json` beside the manifest. The loader refuses a `dir`, because a plugin ships the release's index, never its source |
| `name` | `^[a-z][a-z0-9-]*$` | Optional | Optional | Defaults to the repo name. A platform's scope name, or the name that a package's page answers to. Must not be `language`, `builtin`, a name that this server ships, or the name of another corpus |
| `description` | string | Required | For a page | One line, shown by `list_roc_index(kind: "scopes")` |
| `purpose` | string, at most 60 chars | By `validate` | Optional | A few words for the list that a caller selects from. If absent, the list uses `description` |
| `overview` | path | Optional | Optional | The page that `get_roc_syntax(scope: "<name>")` returns for a platform, or that `get_roc_syntax(topic: "<name>")` returns for a package |
| `examples` | path | Optional | Optional | Worked programs, listed by `list_roc_index(kind: "examples")` |
| `topics` | array | Optional | Optional | Programs served by name. Each one must also be under a `checks` directory |
| `checks` | array of paths | By the `roc check` check | By the `roc check` check | Directories of complete programs that `validate` compiles, in addition to `examples`. Two corpora can share one directory |
| `languages` | array | Optional | Optional | Languages other than Roc that the topics and examples ship files in. See below |
| `docs` | path | Optional | Refused | Prose bundled unchanged. Only a scope serves it |
| `scaffold` | path | For `roc_check` | Refused | The app that `roc_check` wraps a caller's bare source in |
| `sample` | path | By the `roc_check` check | Refused | Bare source with no header, which is the input that `roc_check` receives. `validate` compiles it through the scaffold |

A topic entry takes `name`, `file`, `description`, `keywords` and an optional
`files`:

| Topic field | Is |
|---|---|
| `file` | A `.roc` program, a `.md` page, or a file in a declared language |
| `files` | More files, served after `file` in order. Each is a `.roc` file or a file in a declared language. Not allowed on a `.md` topic |

A topic with `files`, or with a `file` in a declared language, is served as
one page. Each file has its path as a `###` heading and sits in its own fence:
`roc` for a `.roc` file, the declared fence otherwise. One file of each topic
must be an app under a `checks` directory, because the gate checks a template
through the app that imports it. The `topics` row counts topics by that app.

## Languages other than Roc

A corpus can ship source in another language, such as a template that a tool
of the platform compiles to a Roc module:

```json
"languages": [
  { "extension": ".boink", "fence": "boink", "description": "Boink template: HTML markup with {expr} holes and <script lang=\"roc\"> blocks", "compiles": true, "stage": ".boink" }
]
```

| Field | Rule |
|---|---|
| `extension` | A dot and lowercase words, as `.boink`. Not `.roc` or `.md`. Unique in the corpus |
| `fence` | Matches `[a-z0-9-]+`, and is not `roc` |
| `description` | One line that tells a reader what such a file is |
| `compiles` | Optional. `true` when a file in this language compiles to a Roc module: the `.roc` of the same stem beside it (`Board.boink` to `Board.roc`), or one under `stage` |
| `stage` | Optional, with `compiles`. The directory beside an app where the tool writes a complete copy of the app with its modules, as `<stage>/<app>/<app>.roc`: `".boink"` for Boink. It starts with a dot. The gate compiles that copy in place of the app, and nothing generated is beside the sources |

This field is data only. A manifest never names a tool to run, so the host
runs nothing for these files. The generated `.roc` module and the app that
imports it are what `roc check` compiles. A declared language allows three
things:

1. A topic serves files in that language.
2. An example directory `examples/<name>/` with an `app.roc` serves its files
   in that language, then `app.roc`. `get_roc_syntax(topic: "<corpus>/<name>")`
   reads them, and `list_roc_index(kind: "examples")` lists the directory beside
   the flat `<name>.roc` files.
3. An overview block fenced with that language must be in a file with that
   extension under `checks`, as a run of whole lines up to indentation.

With `compiles`, the generated `<stem>.roc` (and a file the tool writes under
its name, as `<stem>.roc.map`), or everything under `stage`, is build output. The gate still checks it
through the app that imports it, but no reader is served it: an example
directory leaves it out, and the loader refuses it as a topic file. Serve the
template, which is what an app author writes.

Build output is not in git: ignore the `stage`, or list the modules
in a `.gitignore`. CI never runs the tool, so it cannot compile such a plugin,
and the plugin is validated as a fork plugin is. Write the modules, run
`plugin validate <dir> --attest`, and commit `BUILD-PROOF`, which CI checks
with `validate --offline --proof`. The `compiled` row of `validate` fails
while a template has no module: none beside it, or, with
`stage`, no staged app at or above its directory. The proof's digest leaves out the
modules and every other file that git ignores (a tool's staging directory),
so a checkout with none of them has the same digest.

The loader refuses a topic file whose extension no language of its corpus
declares, and so `validate` fails the `manifest` row. An older host ignores
`languages` and `files`. It serves the first file of a topic in a roc fence,
and it serves no example directory.

Every path is relative to the manifest. This host resolves each path against the
directory that it read the manifest from. It refuses a path that climbs out with
`..`, and does not follow it.

## A platform and its package in one plugin

When a platform's API uses a package's types, ship both. joy's `render` returns
joy-html's `Html`, so the two are one plugin.

The loader applies one rule to the pair: a package that a plugin ships must be
the release that the plugin's own platform pins. The compiler treats two
releases of one package with different content as two nominal types. Thus any
other release documents an app that nobody can write, and the loader refuses the
plugin and names both versions.

The host reads what the platform was compiled against from the
`packages { ... }` block in the platform's header. The manifest never repeats
it, because a manifest field can drift and the header cannot.

## Detection

The host detects a platform by its release URL, and the host builds the
pattern:

```
<repo>/releases/download/(\d+\.\d+\.\d+(?:-<prerelease>)?)/      a GitHub release
https://<host>/<dir>/(<12 hash chars>)\w*\.tar\.(zst|br|gz)        anywhere else
```

The manifest declares fields and not a pattern, by design. A regex from a
manifest that this server did not write adds no value. It only gives a way to
hang the process with a crafted app header, and a release URL already pins every
Roc platform. Capture group 1 is the version that the app pinned.

Result for you: an app header must contain a real release URL, or detection does
not match. The `roc_check` check in `validate` also needs that URL to give a
meaningful result, so do not try to work around this requirement.

## Packages and the boundary

A package's id is the repo path in its URL, and that id is the namespace
identity. Thus one package keeps one namespace across releases. Two providers of
`roc-lang/http` are two candidates for one namespace, not two separate corpora.

No manifest field overrides a boundary refusal, and there will be none. `force`
belongs to the end-user, who sets it in their own configuration, so a plugin
cannot vouch for itself. `reference/package-plugin.md` lists the two places
where the end-user can set it.

## The compatibility contract

| Rule | Means |
|---|---|
| The host ignores unknown fields | A plugin built for a newer host still loads on an older one |
| Every field added later is optional, with a default | An older plugin still loads on a newer host |
| A field never gets a new meaning under an existing name | Fields are added, never repurposed |
| The host reports the `schema` version and never refuses a plugin because of it | A host update never invalidates an installed plugin |

`src/testdata/plugin-v1/` is the frozen fixture that holds this repo to the
contract. It has a platform and a package in one manifest, it uses every field,
and `src/scopes.test.ts` asserts it field by field. It can gain fields as the
schema grows. No field in it may change meaning.

## What a bad manifest costs

Only the failure in the first row makes the server exit. It is the one failure
that the server cannot partly accept, because the operator wrote a name and it
resolved to nothing.

| Failure | The server |
|---|---|
| A declared plugin does not resolve at all | Exits with a non-zero code, and writes the reason to stderr |
| The manifest is unreadable or malformed, or a release is not indexed | Skips that plugin, loads the rest, and reports a diagnostic |
| It carries fields that this host does not know | Loads it |
| A corpus file fails to parse | Skips the file, keeps the plugin, and reports a diagnostic |
| Two plugins claim one name | Keeps the first plugin, skips all of the second plugin, and reports a diagnostic |
| A package override is refused, and the namespace has no provider | Resolves, reports a diagnostic, and answers lookups with a note |

Diagnostics go to stderr at startup, where an operator looks, and to
`list_roc_index(kind: "scopes")`, where a model looks. `plugin doctor` prints
both without a server start, so use it to find all of these problems.
