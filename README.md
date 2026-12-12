# VI:MP public resources

Curated [VI:MP](https://github.com/bcortezf/VI-MP) server resources anyone can install: a small **catalog** (`catalog.json`) plus
source under `resources/`. Packages are released as zip files on GitHub Releases.

## Catalog URL

After the first release, clients and the site can load:

- **GitHub raw (always):** `https://raw.githubusercontent.com/bcortezf/vimp-resources/main/catalog.json`
- **vimp.app (planned):** mirror the same file at `https://vimp.app/catalog/resources.json` from this repo in CI

## Install a package (example: vimp-trainer)

1. Open [catalog.json](./catalog.json) and pick a `download` URL (or use [Releases](https://github.com/bcortezf/vimp-resources/releases)).
2. Verify the zip: `certutil -hashfile vimp-trainer.zip SHA256` (Windows) and compare with `sha256` in the catalog.
3. Extract into your server `resources` folder so you have `resources/vimp-trainer/fxmanifest.lua`.
4. In `server.cfg`, add the package `ensure` line (see catalog) and any ACE lines from the resource README.

## Submit your resource

See [CONTRIBUTING.md](./CONTRIBUTING.md).

## Layout

| Path | Purpose |
|---|---|
| `catalog.json` | Public index (ids, versions, download URLs, hashes) |
| `catalog.schema.json` | Shape of the catalog |
| `resources/<id>/` | Source tree (FiveM-style `fxmanifest.lua`) |
| `scripts/package.ps1` | Build `<id>.zip` for releases |
| `scripts/validate-catalog.ps1` | CI validation |

## License

Each resource ships its own license in its folder. The catalog and tooling in this repository are GPL-3.0-or-later unless noted otherwise.