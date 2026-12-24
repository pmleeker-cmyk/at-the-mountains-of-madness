$dir = "$env:USERPROFILE\.mountains-of-madness"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$target = Join-Path $dir "index.html"
$tmp = "$target.tmp"
try {
  Invoke-WebRequest -Uri "https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/src/index.html" -OutFile $tmp -UseBasicParsing
  Move-Item -Force $tmp $target
} catch {
  if (-not (Test-Path $target)) { throw "Could not download game from GitHub." }
}
Start-Process $target
