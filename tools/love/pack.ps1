# 게임을 build/paljakiwi.love 로 묶는다(Android·배포용). 시험 폴더는 뺀다.
# Compress-Archive(PS 5.1)는 경로를 \ 로 저장해 Android에서 못 읽으므로 / 로 직접 넣는다.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$src = Join-Path $root "PaljakiwiLove"
$out = Join-Path $root "build"
New-Item -ItemType Directory -Force $out | Out-Null
$dest = Join-Path $out "paljakiwi.love"
if (Test-Path $dest) { Remove-Item $dest }
$zip = [System.IO.Compression.ZipFile]::Open($dest, "Create")
try {
  Get-ChildItem $src -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($src.Length + 1).Replace("\", "/")
    if (-not $rel.StartsWith("tests/")) {
      [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel) | Out-Null
    }
  }
} finally { $zip.Dispose() }
Write-Output $dest
