Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root 'ios\Runner\Assets.xcassets\AppIcon.appiconset'
$files = Get-ChildItem -LiteralPath $dir -Filter 'Icon-App-*.png'
foreach ($f in $files) {
    $src = [System.Drawing.Image]::FromFile($f.FullName)
    try {
        $bmp = [System.Drawing.Bitmap]::new($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        try {
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            try {
                $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $g.DrawImage($src, 0, 0, $src.Width, $src.Height)
            } finally { $g.Dispose() }
            $tmp = "$($f.FullName).tmp.png"
            $bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
        } finally { $bmp.Dispose() }
    } finally { $src.Dispose() }
    Move-Item -Force -LiteralPath $tmp -Destination $f.FullName
}
Write-Output "stripped alpha on $($files.Count) iOS icons"
