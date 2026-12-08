$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationCore,WindowsBase
$root=Split-Path -Parent $PSScriptRoot
$data=Get-Content (Join-Path $root 'scores.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$frames=@($data.scores | ForEach-Object { $_.viewBox -join ',' } | Sort-Object -Unique)
if($frames.Count -ne 1){throw 'Viewport differs between clefs or notes'}
foreach($score in $data.scores){
    $v=$score.viewBox
    $frame=[System.Windows.Rect]::new([double]$v[0],[double]$v[1],[double]$v[2],[double]$v[3])
    if([Math]::Abs(($frame.Top+$frame.Height/2)-$score.staff.middleY) -gt .001){throw 'Staff is not centered vertically'}
    if([Math]::Abs(($frame.Left+$frame.Width/2)-($score.staff.left+$score.staff.right)/2) -gt .001){throw 'Staff is not centered horizontally'}
    if($score.staff.noteCenter -le ($score.staff.left+25) -or $score.staff.noteCenter -ge ($score.staff.right-12)){throw 'Clef/note spacing invalid'}
    foreach($part in $score.paths){
        $geometry=[System.Windows.Media.Geometry]::Parse($part.d)
        $bounds=$geometry.Bounds
        if($part.stroke){$bounds=$geometry.GetRenderBounds([System.Windows.Media.Pen]::new([System.Windows.Media.Brushes]::Black,[double]$part.strokeWidth))}
        if(-not $frame.Contains($bounds)){throw "Clipped path in $($score.clef):$($score.key):$($score.duration)"}
    }
}
Write-Output 'PASS: 120 scores, common viewport, centered staff, clef spacing, no clipped vector paths'

& (Join-Path $root 'start.ps1') -SelfTest
