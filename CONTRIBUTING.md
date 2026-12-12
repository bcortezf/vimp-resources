# Contributing a resource

Anyone can propose a listing. We do **not** host arbitrary uploads: you keep the source in this repo (or link to your fork), and releases are built from `resources/<id>/`.

## Requirements

- VI:MP-compatible resource (`fxmanifest.lua`, Lua 5.4 as VI:MP expects).
- Folder name equals resource name equals catalog `id` (e.g. `my-mode`).
- README in the resource folder: install steps, `server.cfg` lines, permissions, minimum VI:MP version.
- Open-source license compatible with distribution (GPL-3.0-or-later is common for VI:MP ecosystem tools).
- No malware, no credential stealing, no hidden network endpoints. PRs are reviewed.

## Steps

1. Add `resources/<id>/` with your resource.
2. Run `scripts/package.ps1 -Id <id>` locally and note the printed `sha256`.
3. Add an entry to `catalog.json` (copy an existing package). Set `version` to match `fxmanifest.lua`.
4. Open a PR. CI runs `scripts/validate-catalog.ps1`.
5. After merge, a maintainer tags `vimp-<id>-<version>` (e.g. `vimp-trainer-1.4.0`). GitHub Actions attaches the zip to a Release and updates nothing else—you must set `download` and `sha256` in `catalog.json` to match that release (or open a follow-up PR with the hash from the workflow log).

## Fork-only packages

If you prefer your own GitHub repo, you can still open a PR here that only adds a catalog entry pointing at **your** release URL and `sha256`. We may list it under a community tier later; for now all entries are reviewed the same way.