# example-effect-workbench

Standalone example repository (`opraying/example-effect-workbench`), migrated from `holt` `apps/effect-workbench-mbt`.
Standalone example under `mbt-examples/` (paired with `boom/holt`, `boom/studio`, and `boom/design-studio`); build and release independently.

- Consume only public SDKs (`opraying/verx`, `verx/effect` for MoonBit; `verx` / `@verx/*` / `@holt/*` published/linked packages for TS). Never import `opraying/holt/*` internals.
- Check before committing: `moon check --deny-warn --target native` and `--target js` (per `supported_targets`).
- Temp files go in `scratchpad/` (gitignored); never commit `node_modules/`, `_build/`, `.build/`, `.mooncakes/` or `dist/`.
- Version lives in this repo (`moon.mod`/`package.json` + `holt.jsonc`); tag releases here, not in `holt`.
