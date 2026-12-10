# Compares Studio's scripts with src/ on disk, like `lune run tools/SyncCheck <file>`, for a PC where Windows Smart App
# Control blocks lune.exe. <file> is the output of tools/SyncStudio.luau run in Studio (Edit). Same hash: strip CR and
# trailing newlines, then x = (x * 31 + byte) mod 1e9+7. Usage: powershell -File tools/SyncCheck.ps1 -StudioList <file>
param([string]$StudioList)
$root = Join-Path (Split-Path -Parent $PSScriptRoot) "src"
function Get-Hash([string]$path) {
  $bytes = [System.IO.File]::ReadAllBytes($path)
  $list = New-Object System.Collections.Generic.List[byte]
  foreach ($b in $bytes) { if ($b -ne 13) { $list.Add($b) } }
  while ($list.Count -gt 0 -and $list[$list.Count - 1] -eq 10) { $list.RemoveAt($list.Count - 1) }
  [long]$x = 0
  foreach ($b in $list) { $x = ($x * 31 + $b) % 1000000007 }
  return $x
}
$disk = @{}
foreach ($top in "Server", "Client", "Shared") {
  Get-ChildItem "$root\$top" -Recurse -Filter "*.luau" | ForEach-Object {
    $rel = $_.FullName.Substring(("$root\$top\").Length) -replace "\\", "/"
    $class = if ($rel -like "*.server.luau") { "Script" } elseif ($rel -like "*.local.luau") { "LocalScript" } else { "ModuleScript" }
    $name = $rel -replace "\.server\.luau$", "" -replace "\.local\.luau$", "" -replace "\.luau$", ""
    $disk["$top/$name"] = "$class=$(Get-Hash $_.FullName)"
  }
}
$studio = @{}
foreach ($line in Get-Content $StudioList) { if ($line -match "^([^=]+)=([^=]+)=(\d+)$") { $studio[$matches[1]] = "$($matches[2])=$($matches[3])" } elseif ($line.Trim()) { "STUDIO: $line" } }
$problems = 0
foreach ($k in $disk.Keys) { if (-not $studio.ContainsKey($k)) { "missing in Studio: $k"; $problems++ } elseif ($studio[$k] -ne $disk[$k]) { "differs: $k (disk $($disk[$k]), Studio $($studio[$k]))"; $problems++ } }
foreach ($k in $studio.Keys) { if (-not $disk.ContainsKey($k)) { "only in Studio: $k"; $problems++ } }
"disk $($disk.Count), Studio $($studio.Count), problems $problems"
