param(
  [Parameter(Mandatory=$true)][string]$Godot,
  [int]$Port=27456
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$report=Join-Path ([IO.Path]::GetTempPath()) ('Nightweave-pause-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($report)
$processes=@()
try {
  foreach($role in @('host','join')) {
    $out=Join-Path $report "$role.log"; $err=Join-Path $report "$role.err"
    $arguments='--headless --path "{0}" --log-file "{1}" --script res://tests/pause_runner.gd -- --{2} {3}' -f $root,(Join-Path $report "$role-engine.log"),$role,$Port
    $p=Start-Process -FilePath $Godot -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    $processes += $p
    if($role -eq 'host') {Start-Sleep -Milliseconds 600}
  }
  $failed=$false
  foreach($p in $processes) {
    if(-not $p.WaitForExit(48000)){throw "Godot test timeout, PID $($p.Id)"}
    $p.Refresh(); if($p.ExitCode -ne 0){$failed=$true}
  }
  $logs=Get-ChildItem -LiteralPath $report -File
  $logs | Where-Object Name -Match '^(host|join)\.(log|err)$' | ForEach-Object {Get-Content -LiteralPath $_.FullName}
  if($logs | Select-String -Pattern 'SCRIPT ERROR:|^ERROR:|^FAIL '){$failed=$true}
  if(-not (Select-String -LiteralPath (Join-Path $report 'host.log') -Pattern '^PAIR RESULT PASS')){$failed=$true}
  Write-Output "Logs: $report"; if($failed){exit 1}
} finally {
  foreach($p in $processes){if(-not $p.HasExited){$p.Kill();$p.WaitForExit()};$p.Dispose()}
}
exit 0
