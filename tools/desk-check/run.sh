#!/bin/bash
# Pictures and speed from the real graphics card: runs an exported x64 build in the desktop's logged-in Windows session (R107).
#   tools/desk-check/run.sh <lane> <folder with evensong.exe> <list> <folder for the results>
# list: lines "shot|<name>|<game flags>", "bench|<name>|<game flags>" or "script|<file beside the list>.gd|<game flags>" (the files it extends go along; e.g. shot|night|--time=night --test-altar-tier=2)
# Needs the ssh alias "win" (or DESK=<alias>), so it runs outside the agent's sandbox. One check at a time on the machine (flock).
# It leaves C:\Dev\evensong-check\<lane> (build, results) and nothing else: the scheduled task is removed at the end.
set -eu
lane=$1; exe=$2/evensong.exe; list=$3; got=$4
case $lane in *[!a-z0-9]*|'') echo "lane: small letters and digits only"; exit 2;; esac
desk=${DESK:-win}; dir="C:\\Dev\\evensong-check\\$lane"; ftp="/C:/Dev/evensong-check/$lane"; here=$(cd "$(dirname "$0")" && pwd)
exec 9> /tmp/evensong-desk.lock; flock 9
ps() { printf '%s' "\$ProgressPreference='SilentlyContinue'; [Console]::OutputEncoding=[Text.Encoding]::UTF8; $1" | iconv -t UTF-16LE | base64 -w0; }
win() { timeout "$1" ssh -o BatchMode=yes "$desk" powershell -NoProfile -EncodedCommand "$(ps "$2")" 2>&1 | tr -d '\r'; }
sum=$(sha256sum "$exe" | cut -d' ' -f1)
there=$(win 30 "New-Item -ItemType Directory -Force '$dir' | Out-Null; if (Test-Path '$dir\\evensong.exe') { (Get-FileHash '$dir\\evensong.exe').Hash.ToLower() }" | grep -E '^[0-9a-f]{64}$' || true)
mkdir -p "$got"; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sed 's/$/\r/' "$list" > "$tmp/list.txt"; cp "$here/run.ps1" "$tmp/run.ps1"
{ echo "cd $ftp"; echo "put $tmp/list.txt"; echo "put $tmp/run.ps1"; sed -n 's/^script|\([^|]*\)|.*/\1/p' "$list" | sort -u | while read -r f; do while [ -n "$f" ]; do echo "$f"; f=$(sed -n 's/^extends "\([^"/]*\.gd\)".*/\1/p' "$(dirname "$list")/$f"); done; done | sort -u | while read -r f; do echo "put $(dirname "$list")/$f"; done; [ "$sum" = "$there" ] || echo "put $exe"; } | timeout 170 sftp -q -b - "$desk" > /dev/null
# The task runs as the logged-in person without raised rights; only processes started from this lane's folder are ever closed.
win 420 "\$t='evensong-check-$lane'; Remove-Item '$dir\\done.txt' -ErrorAction SilentlyContinue
\$a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -WindowStyle Hidden -File $dir\\run.ps1'
\$p = New-ScheduledTaskPrincipal -UserId (whoami) -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName \$t -Action \$a -Principal \$p -Force | Out-Null
try { Start-ScheduledTask -TaskName \$t; for (\$i = 0; \$i -lt 390 -and -not (Test-Path '$dir\\done.txt'); \$i++) { Start-Sleep 1 } }
finally { Unregister-ScheduledTask -TaskName \$t -Confirm:\$false }
if (Test-Path '$dir\\done.txt') { 'finished' } else { 'NOT finished'; Get-Process evensong -ErrorAction SilentlyContinue | Where-Object { \$_.Path -like '$dir\\*' } | Stop-Process -Force; Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | Where-Object { \$_.CommandLine -like '*evensong-check/$lane/*' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force } }"
printf 'cd %s/out\nlcd %s\nget *\n' "$ftp" "$got" | timeout 120 sftp -q -b - "$desk" > /dev/null
cat "$got"/slow.txt 2>/dev/null || true
grep -hE "ERROR" "$got"/*.txt | sort | uniq -c | head -20 || true
