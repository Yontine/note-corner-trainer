param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationCore,WindowsBase
$data=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
$allBounds=[System.Windows.Rect]::Empty
foreach($score in $data.scores) {
    foreach($item in $score.paths) {
        $geometry=[System.Windows.Media.Geometry]::Parse($item.d)
        $bounds=$geometry.Bounds
        if($item.stroke) {
            $pen=[System.Windows.Media.Pen]::new([System.Windows.Media.Brushes]::Black,[double]$item.strokeWidth)
            $bounds=$geometry.GetRenderBounds($pen)
        }
        $allBounds=[System.Windows.Rect]::Union($allBounds,$bounds)
    }
}
if($allBounds.IsEmpty){throw 'Empty score bounds'}
$centerY=[double]$data.scores[0].staff.middleY
$padding=5.0
$halfHeight=[Math]::Max($centerY-$allBounds.Top,$allBounds.Bottom-$centerY)+$padding
# 所有谱号、音高、时值共享同一视口；五线谱中心固定，不因谱号或加线变化而跳动。
$viewBox=@(($allBounds.Left - $padding),($centerY - $halfHeight),($allBounds.Width + 2*$padding),(2*$halfHeight))
foreach($score in $data.scores){$score.viewBox=$viewBox}
[System.IO.File]::WriteAllText((Resolve-Path -LiteralPath $Path).ProviderPath,($data | ConvertTo-Json -Depth 30 -Compress),[System.Text.UTF8Encoding]::new($false))
Write-Output ('Common staff-centered viewport: '+($viewBox -join ', '))
