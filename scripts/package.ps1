# Build release zips from resources/<id>/ folders. Each zip contains one top-level folder named <id>.
param(
    [Parameter(Mandatory)][string]$Id,
    [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..").Path
if (-not $OutDir) { $OutDir = Join-Path $root 'dist' }
$src = Join-Path $root "resources\$Id"
if (-not (Test-Path (Join-Path $src 'fxmanifest.lua'))) {
    Write-Error "Missing resources\$Id\fxmanifest.lua"
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$zip = Join-Path $OutDir "$Id.zip"
if (Test-Path $zip) { Remove-Item $zip }
$stage = Join-Path $env:TEMP "vimp-pack-$Id"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force -Path (Join-Path $stage $Id) | Out-Null
robocopy $src (Join-Path $stage $Id) /E /XD .git node_modules /NFL /NDL /NJH /NJS /nc /ns /np | Out-Null
if ($LASTEXITCODE -ge 8) { Write-Error "robocopy failed: $LASTEXITCODE" }
Compress-Archive -Path (Join-Path $stage $Id) -DestinationPath $zip -Force
Remove-Item -Recurse -Force $stage
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
Write-Output "Wrote $zip"
Write-Output "sha256=$hash"