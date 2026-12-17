# Effect Workbench — `example-effect-workbench`

Standalone example app, independently built and released. It was migrated out of the
`holt` monorepo (`apps/effect-workbench-mbt` at holt `286a30230`) into its own repository, like
`studio` and `design-studio`, keeping only the public `opraying/verx` / `verx/effect`
SDK surface.

MoonBit + Effect (`verx/effect`) workbench example: Effect programs, Schema, Schedule, State, Stream and Persistence driving a JS-target UI.

## Build

> **Registry note:** `verx/effect@0.12.0` is not yet published to the MoonBit registry
> (its `holt/effect` base is likewise unpublished), so a plain `moon check` cannot resolve it
> yet. Attach the sibling `holt` checkout's SDK members — e.g. a temporary `moon.work` listing
> `<path-to-holt>/exports/effect-mbt` and `<path-to-holt>/guest/effect` (never commit `moon.work`), or
> `mbt-workspace ws init --extra-member <this-repo>` — until `verx/effect` is published, after
> which this repo checks fully standalone like the other examples.

```bash
# Set MOON_HOME to your local registry, e.g. <path-to-local-registry>/moon-home
: "${MOON_HOME:?set MOON_HOME to <path-to-local-registry>/moon-home}"
export MOON_HOME
moon check --deny-warn --target js
```

Dependencies are the published MoonBit registry packages pinned in `moon.mod` (`opraying/verx`, `verx/effect`, …). No `opraying/holt/*` internal package is imported.

App builds (native shells, Hermes bundles, web) go through the `verx` toolchain
manifest `holt.jsonc` in this repo:

```bash
"${HOLT_ROOT:?set HOLT_ROOT to <path-to-holt>}/toolchain/scripts/verx" build . --platform macos
"${HOLT_ROOT:?set HOLT_ROOT to <path-to-holt>}/toolchain/scripts/verx" build . --platform web
```

(Or any installed `verx` binary: `verx build . --platform macos`.)

## Release

Independent of `holt` releases: bump `version` in ``moon.mod` and in `holt.jsonc`,
then tag `v<version>` in this repository.

## Layout

| Path | Role |
| --- | --- |
| `holt.jsonc` | verx app manifest (`name`/`id`/`entry`/`output`/`platforms`) |
| ``moon.mod` / `moon.pkg` | standalone module/package manifest |
| `main.mbt`/`main.tsx` | entry point |

Targets: {targets}.
