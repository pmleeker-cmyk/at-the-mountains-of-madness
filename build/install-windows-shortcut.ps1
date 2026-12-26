$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoDir = (Resolve-Path (Join-Path $ScriptDir "..")).Path
$TargetBat = Join-Path $ScriptDir "Play-AtTheMountainsOfMadness.bat"
$Desktop = [Environment]::GetFolderPath("Desktop")
$ShortcutPath = Join-Path $Desktop "At the Mountains of Madness.lnk"

$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut($ShortcutPath)
$Shortcut.TargetPath = $TargetBat
$Shortcut.WorkingDirectory = $RepoDir
$Shortcut.Description = "Pulls latest GitHub updates and launches At the Mountains of Madness"
$Shortcut.Save()

Write-Host "Installed Desktop shortcut: $ShortcutPath"
