Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$outputDir = Join-Path (Get-Location) 'ArtConcepts/2026-12-30_오행아이콘'
New-Item -ItemType Directory -Force -Path $outputDir | Out-Null

$palettes = @(
    @{ Main='#5CB86E'; Light='#91DC8A'; Dark='#34874A'; Accent='#C2F2A1' },
    @{ Main='#E8634D'; Light='#FFAC6D'; Dark='#B93D39'; Accent='#FFD092' },
    @{ Main='#D19E54'; Light='#EBC784'; Dark='#9D6C38'; Accent='#FFF0B5' },
    @{ Main='#C2CCDE'; Light='#F2F5FB'; Dark='#8393AE'; Accent='#EAC361' },
    @{ Main='#528FE6'; Light='#8BC6FF'; Dark='#2E62B5'; Accent='#F3FBFF' }
)
$ink = [Drawing.ColorTranslator]::FromHtml('#22202C')
$bitmap = New-Object System.Drawing.Bitmap 768,128,([Drawing.Imaging.PixelFormat]::Format32bppArgb)
$graphics = [Drawing.Graphics]::FromImage($bitmap)
$graphics.Clear([Drawing.Color]::Transparent)
$brushes = @{}
$brushes.Ink = New-Object Drawing.SolidBrush($ink)

for ($icon=0; $icon -lt 5; $icon++) {
    foreach ($key in @('Main','Light','Dark','Accent')) {
        $brushes[$key] = New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml($palettes[$icon][$key]))
    }
    $mask = New-Object 'bool[,]' 16,16
    if ($icon -eq 0) {
        $spans = @(@(3,3,5),@(3,9,11),@(4,2,6),@(4,8,12),@(5,1,13),@(6,1,14),@(7,1,14),@(8,2,13),@(9,3,12),@(10,4,11),@(11,5,10),@(12,6,9),@(13,7,8),@(1,11,12),@(2,10,13),@(3,10,12))
        foreach ($span in $spans) { for ($x=$span[1];$x -le $span[2];$x++) { $mask[$x,$span[0]]=$true } }
    } elseif ($icon -eq 1) {
        foreach ($shift in @(0,5,10)) {
            $spans = @(@(3,4,4),@(4,3,4),@(5,3,4),@(6,2,4),@(7,2,3),@(8,2,3),@(9,1,3),@(10,1,2),@(11,1,1))
            foreach ($span in $spans) { for ($x=($span[1]+$shift);$x -le ($span[2]+$shift);$x++) { $mask[$x,$span[0]]=$true } }
        }
    } elseif ($icon -eq 2) {
        for($y=3;$y -le 13;$y++){ for($x=6;$x -le 9;$x++){ $mask[$x,$y]=$true } }
        for($y=6;$y -le 9;$y++){ for($x=2;$x -le 13;$x++){ $mask[$x,$y]=$true } }
        $mask[7,1]=$true; $mask[8,1]=$true
        for($x=6;$x -le 9;$x++){ $mask[$x,2]=$true }
        $mask[5,3]=$true; $mask[10,3]=$true
    } elseif ($icon -eq 3) {
        $spans = @(@(2,7,8),@(3,2,3),@(3,7,8),@(3,12,13),@(4,2,4),@(4,6,9),@(4,11,13),@(5,2,5),@(5,6,9),@(5,10,13),@(6,2,13),@(7,2,13),@(8,3,12),@(9,3,12),@(10,3,12),@(11,2,13),@(12,2,13),@(13,3,12))
        foreach ($span in $spans) { for ($x=$span[1];$x -le $span[2];$x++) { $mask[$x,$span[0]]=$true } }
    } else {
        $spans = @(@(1,7,8),@(2,7,8),@(3,6,9),@(4,5,10),@(5,4,11),@(6,3,12),@(7,2,13),@(8,1,14),@(9,1,14),@(10,1,14),@(11,2,13),@(12,3,12),@(13,5,10),@(14,7,8))
        foreach ($span in $spans) { for ($x=$span[1];$x -le $span[2];$x++) { $mask[$x,$span[0]]=$true } }
    }
    for($y=0;$y -lt 16;$y++){
        for($x=0;$x -lt 16;$x++){
            if ($mask[$x,$y]) { continue }
            $near = $false
            if ($x -gt 0 -and $mask[($x-1),$y]) { $near=$true }
            if ($x -lt 15 -and $mask[($x+1),$y]) { $near=$true }
            if ($y -gt 0 -and $mask[$x,($y-1)]) { $near=$true }
            if ($y -lt 15 -and $mask[$x,($y+1)]) { $near=$true }
            if ($near) { $graphics.FillRectangle($brushes.Ink,$icon*160+$x*8,$y*8,8,8) }
        }
    }
    for($y=0;$y -lt 16;$y++){
        for($x=0;$x -lt 16;$x++){
            if (-not $mask[$x,$y]) { continue }
            $key='Main'
            if ($y -le 6 -and $x -le 9) { $key='Light' }
            elseif ($y -ge 10 -or $x -ge 12) { $key='Dark' }
            if ($icon -eq 3) {
                if (($x -eq 7 -or $x -eq 8) -and $y -eq 9) { $key='Accent' }
                if (($x -eq 8 -and $y -eq 5) -or ($x -eq 7 -and $y -eq 6) -or ($x -eq 6 -and $y -eq 7) -or ($x -eq 5 -and $y -eq 8) -or ($x -eq 4 -and $y -eq 9) -or ($x -eq 3 -and $y -eq 10)) { $key='Light' }
            }
            if ($icon -eq 4 -and (($x -eq 8 -and ($y -eq 7 -or $y -eq 9)) -or ($y -eq 8 -and ($x -eq 7 -or $x -eq 9)))) { $key='Accent' }
            $graphics.FillRectangle($brushes[$key],$icon*160+$x*8,$y*8,8,8)
        }
    }
    foreach($key in @('Main','Light','Dark','Accent')){ $brushes[$key].Dispose(); $brushes.Remove($key) }
}
$file = Join-Path $outputDir '원본-오행아이콘.png'
$bitmap.Save($file,[Drawing.Imaging.ImageFormat]::Png)
$graphics.Dispose(); $bitmap.Dispose(); $brushes.Ink.Dispose()
Write-Output $file
