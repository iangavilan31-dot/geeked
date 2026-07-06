# GEEKED — package the mod as a ModLoader-compatible .zip.
#
# GEEKED is a NEW mod (not yet a published Workshop item), so there are two paths:
#
#   1) FAST LOCAL TEST (default -IntoWorkshop): drop the zip into an existing
#      SUBSCRIBED Brotato Workshop item folder. Brotato's ModLoader scans every
#      workshop item folder for ANY *.zip, so GEEKED co-loads next to whatever is
#      already subscribed (e.g. the ShopAdvisor). Launch Brotato THROUGH STEAM.
#      (Steam may revert this on a re-verify — it's for iteration, not release.)
#
#   2) RELEASE: publish GEEKED as its own Workshop item with GodotWorkshopUtility
#      (C:\Games\Brotato\GodotWorkshopUtility.exe), pointing it at the built zip.
#
# IMPORTANT (learned the hard way, see gotcha_brotato_mod_deploy_target): Brotato
# only loads zipped mods from steamapps/workshop/content/1942280/<id>/ AND only on
# a STEAM launch. <game>/mods/ and a standalone Brotato.exe do NOT work.
#
# Usage:
#   pwsh ./deploy.ps1                 # build dist zip + co-load into a workshop folder
#   pwsh ./deploy.ps1 -NoWorkshop     # build dist zip only (for publishing)

param([switch]$NoWorkshop)

$ErrorActionPreference = "Stop"
$MOD_ID = "Gavilan-GEEKED"
$WorkshopContent = "C:\Users\gamer\OneDrive\Pictures\Desktop\New folder (2)\steamapps\workshop\content\1942280"

$src = Join-Path $PSScriptRoot "mods-unpacked\$MOD_ID"
if (-not (Test-Path $src)) { throw "Source mod not found at $src" }

# --- build the zip with forward-slash entry names (Godot's zip reader needs them) ---
$distDir = Join-Path $PSScriptRoot "dist"
if (-not (Test-Path $distDir)) { New-Item -ItemType Directory -Path $distDir | Out-Null }
$zip = Join-Path $distDir "$MOD_ID.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::Open($zip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
	foreach ($f in Get-ChildItem -Recurse -File $src) {
		# skip the mod-manager preview if absent; include everything else under the mod
		$rel = $f.FullName.Substring($src.Length).TrimStart('\', '/') -replace '\\', '/'
		$entryName = "mods-unpacked/$MOD_ID/$rel"
		[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $f.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
	}
} finally {
	$archive.Dispose()
}
Write-Host "Built $MOD_ID.zip -> $zip" -ForegroundColor Green

if ($NoWorkshop) {
	Write-Host "Zip only. To release: publish it as a Workshop item with GodotWorkshopUtility." -ForegroundColor Cyan
	return
}

# --- fast local test: co-load into an existing subscribed workshop item folder ---
if (-not (Test-Path $WorkshopContent)) {
	Write-Host "Workshop content dir not found ($WorkshopContent). Built the zip only." -ForegroundColor Yellow
	Write-Host "Subscribe to any Brotato mod once (so a workshop folder exists), then re-run — or publish GEEKED as its own item." -ForegroundColor Yellow
	return
}
# OneDrive flags the subscribed workshop folder hidden/system, and under
# ErrorActionPreference=Stop a plain Get-ChildItem returns null. .NET's
# GetDirectories ignores attributes and PowerShell error handling entirely.
$itemDir = [System.IO.Directory]::GetDirectories($WorkshopContent) |
	Sort-Object { [System.IO.Directory]::GetLastWriteTime($_) } -Descending |
	Select-Object -First 1
if (-not $itemDir) {
	Write-Host "No workshop item folder under $WorkshopContent — subscribe to a Brotato mod first, or publish GEEKED." -ForegroundColor Yellow
	return
}
$target = Join-Path $itemDir "$MOD_ID.zip"
Copy-Item -Force $zip $target
cmd /c "attrib +P -U `"$target`"" 2>$null | Out-Null
Write-Host "Co-loaded for testing -> $target" -ForegroundColor Green
Write-Host "Launch Brotato via STEAM. Character-select should now list BLAZED / MUNCHIES / BRAIN FOG / COUCH LOCK." -ForegroundColor Cyan
Write-Host "Check %APPDATA%\Brotato\gavilan_geeked_debug.log for the boot log." -ForegroundColor Cyan
