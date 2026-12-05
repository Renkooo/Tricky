# Builds the Windows zip into export\. Run from the repo root on a Windows PC.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$Godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$Version = (Select-String -Path game\project.godot -Pattern '^config/version="(.*)"').Matches[0].Groups[1].Value

& $Godot --headless --path game --import --quit | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Import failed" }
& $Godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
if ($LASTEXITCODE -ne 0) { throw "Tests failed" }

Remove-Item -Recurse -Force export\win -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force export\win\Tricky | Out-Null
& $Godot --headless --path game --export-release "Windows Desktop" ..\export\win\Tricky\Tricky.exe
if ($LASTEXITCODE -ne 0) { throw "Export failed" }
foreach ($d in "maps", "presets", "campaign", "config") {
    New-Item -ItemType Directory -Force "export\win\Tricky\data\$d" | Out-Null
    Copy-Item "game\$d\*.json" "export\win\Tricky\data\$d\" -ErrorAction SilentlyContinue
}
Copy-Item HOW_TO_PLAY.txt, "Tricky Editor.bat" export\win\Tricky\
if (Test-Path game\addons\godotsteam\license.md) {
    Copy-Item game\addons\godotsteam\license.md export\win\Tricky\GodotSteam-LICENSE.md
}
$Zip = "export\Tricky_v${Version}_Windows.zip"
Compress-Archive -Path export\win\Tricky -DestinationPath $Zip -Force
Get-Item $Zip | Select-Object FullName, Length
