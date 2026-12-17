# Copies Skills Menu: Improved into the game's UE4SS mods. settings.ini and tags.ini are only copied when missing
# (keeps your settings and your own tags; an older version's settings.ini is updated, its values kept); -Tags replaces
# tags.ini with the repo's, -Dev turns the probes on.
param(
    [string]$GameBin = "H:\SteamLibrary\steamapps\common\PAYDAY3\PAYDAY3\Binaries\Win64",
    [switch]$Tags,
    [switch]$Dev
)
$mods = Join-Path $GameBin "ue4ss\Mods"
if (-not (Test-Path (Join-Path $GameBin "dwmapi.dll"))) { throw "UE4SS isn't installed in $GameBin (no dwmapi.dll)" }
$src = Join-Path $PSScriptRoot "SkillsMenuImproved"
$dest = Join-Path $mods "SkillsMenuImproved"
foreach ($d in @("Scripts", "dev")) { New-Item -ItemType Directory -Force (Join-Path $dest $d) | Out-Null }
Copy-Item (Join-Path $src "Scripts\*.lua") (Join-Path $dest "Scripts") -Force
Copy-Item (Join-Path $src "settings.schema.json") (Join-Path $dest "settings.schema.json") -Force
$ini = Join-Path $dest "settings.ini"
if ((Test-Path $ini) -and ((Get-Content $ini -Raw) -notmatch "(?m)^\s*animate_cards\s*=")) {
    # settings of a version before 0.9 (no animate_cards line): the new file, with the old values of the keys it still has
    $old = Get-Content $ini -Raw
    $text = Get-Content (Join-Path $src "settings.ini") -Raw
    foreach ($m in [regex]::Matches($old, "(?m)^\s*(\w+)\s*=\s*([^;\r\n]*?)\s*$")) {
        $k, $v = $m.Groups[1].Value, $m.Groups[2].Value
        $text = [regex]::Replace($text, "(?m)^$k = [^\r\n]*", "$k = $v")
    }
    [IO.File]::WriteAllText($ini, $text)
    Write-Host "settings.ini of an older version replaced (your values kept)"
}
if (-not (Test-Path $ini)) { Copy-Item (Join-Path $src "settings.ini") $ini }
if ($Dev) {
    $text = [regex]::Replace((Get-Content $ini -Raw), "(?m)^dev = \w+", "dev = true")
    [IO.File]::WriteAllText($ini, $text)
}
$tagsIni = Join-Path $dest "tags.ini"
if ($Tags -or -not (Test-Path $tagsIni)) { Copy-Item (Join-Path $src "tags.ini") $tagsIni -Force }
Set-Content (Join-Path $dest "enabled.txt") "" -Encoding ascii
$ver = (Select-String -Path (Join-Path $src "Scripts\main.lua") -Pattern 'local VERSION = "([^"]+)"').Matches[0].Groups[1].Value
Write-Host "Installed Skills Menu: Improved $ver to $dest"
