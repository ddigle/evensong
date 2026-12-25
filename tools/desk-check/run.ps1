# Runs on the desktop's Windows, in the logged-in session (started by run.sh through a one-time scheduled task).
# list.txt: one line per run: shot|<name>|<flags after -->, script|<name>.gd|<flags after --> (a SceneTree script beside the list, run by the
# desktop's Godot on the build's files; OUT = the results' folder) or bench|<name>|<flags after -->. Shots and scripts run four at a time, benches alone after them.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $here
Remove-Item done.txt, out\* -ErrorAction SilentlyContinue
New-Item -ItemType Directory out -Force | Out-Null
$exe = Join-Path $here 'evensong.exe'
$out = ($here -replace '\\', '/') + '/out'
function Begin($name, $words) {
	Start-Process $exe -ArgumentList $words -PassThru -RedirectStandardOutput "out\$name.txt" -RedirectStandardError "out\$name.err.txt"
}
function Finish($p, $name, $seconds) {
	if (-not $p.WaitForExit($seconds * 1000)) { $p.Kill(); Add-Content out\slow.txt "$name was still running after $seconds s and was closed" }
}
$runs = @(Get-Content list.txt -Encoding UTF8 | Where-Object { $_ -match '\|' } | ForEach-Object { , ($_ -split '\|', 3) })
$shots = @($runs | Where-Object { $_[0] -eq 'shot' })
for ($i = 0; $i -lt $shots.Count; $i += 4) {
	$group = @($shots[$i..([Math]::Min($i + 3, $shots.Count - 1))] | ForEach-Object {
		[pscustomobject]@{ Name = $_[1]; P = Begin $_[1] "-- --no-save --scale=4 --frames=150 --screenshot=$out/$($_[1]).png $($_[2])" } })
	foreach ($g in $group) { Finish $g.P $g.Name 60 }
}
$env:OUT = $out
$scripts = @($runs | Where-Object { $_[0] -eq 'script' })
for ($i = 0; $i -lt $scripts.Count; $i += 4) {
	$group = @($scripts[$i..([Math]::Min($i + 3, $scripts.Count - 1))] | ForEach-Object {
		[pscustomobject]@{ Name = $_[1]; P = Start-Process 'C:\dev\tools\godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe' -PassThru `
			-RedirectStandardOutput "out\$($_[1]).txt" -RedirectStandardError "out\$($_[1]).err.txt" `
			-ArgumentList "--main-pack evensong.exe --resolution 1920x1080 --script $($here -replace '\\', '/')/$($_[1]) -- --no-save $($_[2])" } })
	foreach ($g in $group) {
		if (-not $g.P.WaitForExit(90000)) { taskkill /T /F /PID $g.P.Id | Out-Null; Add-Content out\slow.txt "$($g.Name) was closed after 90 s" }
	}
}
foreach ($r in @($runs | Where-Object { $_[0] -eq 'bench' })) {
	Finish (Begin $r[1] "--resolution 1920x1080 -- --bench-seconds=10 --bench-warm=10 --save-dir=$here\saves $($r[2])") $r[1] 90
}
'done' | Set-Content done.txt
