# Render the master SVG at each platform's exact size with Windows PresentationCore.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationCore,WindowsBase
$rootDir=Split-Path $PSScriptRoot -Parent
[xml]$svg=Get-Content -Raw (Join-Path $rootDir 'assets/brand/pucallpa-market.svg')
$shape=[Windows.Media.Geometry]::Parse('F0 '+$svg.svg.path.d)
$convert=[Windows.Media.BrushConverter]::new()
$red=$convert.ConvertFromString($svg.svg.rect.fill)
$yellow=$convert.ConvertFromString($svg.svg.path.fill)
function Write-Logo([string]$relative,[int]$size) {
 $visual=[Windows.Media.DrawingVisual]::new()
 $ctx=$visual.RenderOpen()
 $ctx.PushTransform([Windows.Media.ScaleTransform]::new($size/100.0,$size/100.0))
 $ctx.DrawRectangle($red,$null,[Windows.Rect]::new(0,0,100,100))
 $ctx.DrawGeometry($yellow,$null,$shape)
 $ctx.Pop()
 $ctx.Close()
 $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new($size,$size,96,96,[Windows.Media.PixelFormats]::Pbgra32)
 $bitmap.Render($visual)
 $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new()
 $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
 $stream=[IO.File]::Create((Join-Path $rootDir $relative))
 try {$encoder.Save($stream)} finally {$stream.Dispose()}
}
Write-Logo 'assets/images/market-mark.png' 320
Write-Logo 'web/favicon.png' 48
foreach ($s in 192,512) {
 Write-Logo "web/icons/Icon-$s.png" $s
 Write-Logo "web/icons/Icon-maskable-$s.png" $s
}
@{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator() | ForEach-Object {
 Write-Logo "android/app/src/main/res/mipmap-$($_.Key)/ic_launcher.png" $_.Value
}

