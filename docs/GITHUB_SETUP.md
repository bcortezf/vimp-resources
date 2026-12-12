# Publish on GitHub (bcortezf/vimp-resources)

The catalog URLs in `catalog.json` expect a **public** repo:

`https://github.com/bcortezf/vimp-resources`

## One-time setup

1. On GitHub, create a new **public** repository named `vimp-resources` (empty: no README).
2. From this folder:

```powershell
cd C:\Projects\vimp-resources-repo
git push -u origin main
```

3. Create the first release zip (CI can do this too):

```powershell
git tag vimp-trainer-1.4.0
git push origin vimp-trainer-1.4.0
```

GitHub Actions will attach `vimp-trainer.zip` to the release. Confirm the `sha256` in `catalog.json` matches the workflow log (it should match a local `scripts/package.ps1 -Id vimp-trainer` run).

## Mirror catalog on vimp.app (optional)

Copy `catalog.json` to the site deploy (e.g. `catalog/resources.json` on Cloudflare Pages) on each push to `main`.