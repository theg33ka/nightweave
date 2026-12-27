param(
 [Parameter(Mandatory=$true)][string]$Godot,
 [Parameter(Mandatory=$true)][string]$ReleaseDir,
 [Parameter(Mandatory=$true)][string]$GodotLicenseDir,
 [string]$GameRoot=(Split-Path $PSScriptRoot -Parent),
 [switch]$SkipArchive
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $GameRoot).Path
if (!(Test-Path -LiteralPath (Join-Path $root 'project.godot'))) {throw 'Expected Nightweave project'}
# The purpose of this preflight is to fail if one of the files still comes from a different body revision.
foreach($n in 1..8){
 $hero=Join-Path $root ('assets\heroes\h{0:d2}' -f $n)
 foreach($f in 'portrait.png','body.png','motion.png','cast_walk.png','motion.json'){
  if(!(Test-Path -LiteralPath (Join-Path $hero $f))){throw "Missing: $hero/$f"}
 }
 $manifest=Get-Content -LiteralPath (Join-Path $hero 'motion.json') -Raw | ConvertFrom-Json
 $bodyHash=(Get-FileHash -LiteralPath (Join-Path $hero 'body.png') -Algorithm SHA256).Hash.ToLowerInvariant()
 if($manifest.body_sha256 -ne $bodyHash){throw "Atlas and body mismatch: $hero"}
}
$release=[IO.Path]::GetFullPath($ReleaseDir)
if(Test-Path -LiteralPath (Join-Path $release 'Nightweave-Visual.exe')){throw 'Release already exists; choose a fresh directory'}
[void][IO.Directory]::CreateDirectory($release)
$licenseOut=Join-Path $release 'Licenses'
[void][IO.Directory]::CreateDirectory($licenseOut)
foreach($n in 'Godot-LICENSE.txt','Godot-COPYRIGHT.txt'){
 Copy-Item -LiteralPath (Join-Path $GodotLicenseDir $n) -Destination $licenseOut -Force
}
Copy-Item -LiteralPath (Join-Path $root 'README.md') -Destination (Join-Path $release 'README_RU.txt') -Force
Copy-Item -LiteralPath (Join-Path $root 'docs\HEROES_RU.md') -Destination (Join-Path $release 'HEROES_RU.md') -Force
$exe=Join-Path $release 'Nightweave-Visual.exe'
& $Godot --headless --path $root --editor --import --quit *> (Join-Path $release 'import.log')
if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath (Join-Path $release 'import.log') -Pattern 'SCRIPT ERROR:|^ERROR:')){throw 'Godot import failed'}
& $Godot --headless --path $root --export-release 'Windows Desktop' $exe *> (Join-Path $release 'export.log')
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $exe) -or (Select-String -LiteralPath (Join-Path $release 'export.log') -Pattern 'SCRIPT ERROR:|^ERROR:')){throw 'Godot export failed'}
if ($SkipArchive){Get-Item -LiteralPath $exe | Select-Object Name,Length; Get-FileHash -LiteralPath $exe; exit 0}
$zip=Join-Path $release 'Nightweave-Windows-x64.zip'
Compress-Archive -LiteralPath @($exe,(Join-Path $release 'README_RU.txt'),(Join-Path $release 'HEROES_RU.md'),$licenseOut) -DestinationPath $zip -CompressionLevel Optimal -Force
Get-Item -LiteralPath $exe,$zip | Select-Object Name,Length
Get-FileHash -LiteralPath $zip -Algorithm SHA256 | Select-Object -ExpandProperty Hash
