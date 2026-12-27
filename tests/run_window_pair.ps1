param([Parameter(Mandatory=$true)][string]$Godot,[string]$GameRoot=(Split-Path $PSScriptRoot -Parent),[switch]$Export)
$ErrorActionPreference='Stop'
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class NightWindow {
[DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h,int x);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint id);
}
"@
$r=Join-Path $env:USERPROFILE ('Documents\Nightweave-release\os-window-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($r)
$ps=@()
function Wait-Flag([string]$s,[int]$ms){$t=[Diagnostics.Stopwatch]::StartNew();$f=Join-Path $r $s;while(!(Test-Path -LiteralPath $f) -and $t.ElapsedMilliseconds -lt $ms){Start-Sleep -Milliseconds 60};if(!(Test-Path -LiteralPath $f)){throw "Timeout: $s"}}
try {
 foreach($role in @('host','client')) {
   $head=if($role -eq 'host'){'--headless'}else{'--position 60,60 --resolution 640x360'}
   $spec=if($Export){'--script "'+([IO.Path]::Combine($GameRoot,'tests','window_focus.gd').Replace('\','/'))+'"'}else{'--path "'+$GameRoot+'" --script res://tests/window_focus.gd'}
   $arg='{0} {1} --log-file "{2}" -- --osrole={3} "--report={4}"' -f $head,$spec,(Join-Path $r "$role.log"),$role,$r
   $ps+=Start-Process -FilePath $Godot -ArgumentList $arg -WindowStyle Hidden -PassThru
   if($role -eq 'host'){Start-Sleep -Milliseconds 900}
 }
 Wait-Flag 'client-hwnd' 8000
 $h=[IntPtr]([Int64]::Parse([IO.File]::ReadAllText((Join-Path $r 'client-hwnd'))))
 [uint32]$own=0;[void][NightWindow]::GetWindowThreadProcessId($h,[ref]$own)
 if($own -ne $ps[1].Id){throw 'Window handle does not belong to test client'}
 [void][NightWindow]::ShowWindowAsync($h,9);[void][NightWindow]::SetForegroundWindow($h)
 Wait-Flag 'host-ready' 11500; Wait-Flag 'client-ready' 3500
 [void][NightWindow]::ShowWindowAsync($h,6)
 Start-Sleep -Milliseconds 200
 if(![NightWindow]::IsIconic($h)){throw 'Win32 did not minimize the test window'}
 Wait-Flag 'host-frozen' 5500
 [void][NightWindow]::ShowWindowAsync($h,9);Start-Sleep -Milliseconds 160;[void][NightWindow]::SetForegroundWindow($h)
 if([NightWindow]::IsIconic($h)){throw 'Win32 restore failed'}
 Wait-Flag 'host-pass' 11000;Wait-Flag 'client-pass' 3500
 [IO.File]::WriteAllText((Join-Path $r 'finish'),'ok'); Start-Sleep -Milliseconds 300
 'WIN32 MULTIPLAYER PASS: OS minimize confirmed; host ticks frozen; restore; 5s at both ends'
} finally {
 foreach($p in $ps){if(!$p.HasExited){if(!$p.WaitForExit(900)){$p.Kill();$p.WaitForExit()}}}
 Get-ChildItem -LiteralPath $r -Filter '*.log'|ForEach-Object {Get-Content -LiteralPath $_.FullName -Tail 12}
 "Logs: $r"
}
