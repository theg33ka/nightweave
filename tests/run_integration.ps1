param([Parameter(Mandatory=$true)][string]$Godot,[string]$GameRoot=(Split-Path $PSScriptRoot -Parent),[int]$Port=27849,[switch]$Export)
$ErrorActionPreference='Stop'
$report=Join-Path ([IO.Path]::GetTempPath()) ('Nightweave-integrated-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($report)
$ps=@()
try {
  foreach($role in @('host','join')) {
    $out=Join-Path $report "$role.log"; $err=Join-Path $report "$role.err"
    $conf=if($Export){''}else{'--path "'+$GameRoot+'"'}
    $arg='--headless {0} --log-file "{1}" -- --qa-role={2} "--qa-dir={3}" --qa-port={4}' -f $conf,(Join-Path $report "$role-godot.log"),$role,$report,$Port
    $ps+=Start-Process -FilePath $Godot -ArgumentList $arg -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    if($role -eq 'host'){ Start-Sleep -Milliseconds 1400 }
  }
  $failed=$false
  foreach ($p in $ps) {
     if(-not $p.WaitForExit(55000)){throw "Timeout: $($p.Id)"}
     $p.Refresh(); if($p.ExitCode -ne 0){$failed=$true}
  }
  Get-ChildItem $report -Filter '*.ok'|Sort-Object LastWriteTime | ForEach-Object {"$($_.Name): "+[IO.File]::ReadAllText($_.FullName)}
  if((Get-ChildItem $report -Include @('*.log','*.err') -File -Recurse | Select-String -Pattern 'SCRIPT ERROR:|^ERROR:')) {$failed=$true}
  if(!(Test-Path (Join-Path $report 'host-done.ok')) -or !(Test-Path (Join-Path $report 'join-done.ok'))){$failed=$true}
  Write-Output "Logs: $report";if($failed){Get-ChildItem $report -Filter '*.err'|ForEach-Object {Get-Content $_.FullName -Tail 40};exit 1}
  Write-Output 'INTEGRATION PASS'
} finally {foreach($p in $ps){if(-not $p.HasExited){$p.Kill();$p.WaitForExit()};$p.Dispose()}}
