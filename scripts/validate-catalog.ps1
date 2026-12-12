# Validates catalog.json against catalog.schema.json and resource folders.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..").Path
$catalogPath = Join-Path $root 'catalog.json'
$schemaPath = Join-Path $root 'catalog.schema.json'
if (-not (Test-Path $catalogPath)) { throw 'catalog.json missing' }

# Minimal JSON schema checks (no external deps).
$schema = Get-Content $schemaPath -Raw | ConvertFrom-Json
$catalog = Get-Content $catalogPath -Raw | ConvertFrom-Json
if ($catalog.schema -ne $schema.properties.schema.const) {
    throw "catalog.schema must be $($schema.properties.schema.const)"
}
if (-not $catalog.packages) { throw 'packages array required' }
$ids = @{}
foreach ($p in $catalog.packages) {
    if (-not $p.id -or -not $p.version -or -not $p.download) { throw "package missing id, version, or download" }
    if ($ids.ContainsKey($p.id)) { throw "duplicate id $($p.id)" }
    $ids[$p.id] = $true
    $dir = Join-Path $root "resources\$($p.id)"
    if (-not (Test-Path (Join-Path $dir 'fxmanifest.lua'))) {
        throw "resources\$($p.id) not found (id $($p.id))"
    }
    if ($p.folder -and $p.folder -ne $p.id) { throw "folder must match id for $($p.id)" }
    if ($p.sha256 -and $p.sha256 -notmatch '^[a-f0-9]{64}$') { throw "bad sha256 for $($p.id)" }
}
Write-Output "catalog OK ($($catalog.packages.Count) package(s))"