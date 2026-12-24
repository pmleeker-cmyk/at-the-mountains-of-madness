$repo = "pmleeker-cmyk/at-the-mountains-of-madness"
$appDir = "$env:LOCALAPPDATA\MountainsOfMadness"
New-Item -ItemType Directory -Force -Path $appDir | Out-Null

$release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest"
$asset = $release.assets | Where-Object { $_.name -match '\.exe$' -and $_.name -notmatch 'Setup' } | Select-Object -First 1
if (-not $asset) { throw "Could not find Windows desktop app release on GitHub yet." }

$exe = Join-Path $appDir "MountainsOfMadness.exe"
Write-Host "Downloading native Windows desktop app..."
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $exe -UseBasicParsing
Write-Host "Installed to: $exe"
Write-Host "Launching Mountains of Madness (auto-updates from GitHub on every reopen)..."
Start-Process $exe
