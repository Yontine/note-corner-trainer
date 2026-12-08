param([switch]$ValidateOnly, [switch]$SelfTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$settingsPath = Join-Path $here 'settings.json'

function New-ScoreImage($score) {
    $group = [System.Windows.Media.DrawingGroup]::new()
    $bounds = $score.viewBox
    $rect = [System.Windows.Rect]::new([double]$bounds[0], [double]$bounds[1], [double]$bounds[2], [double]$bounds[3])
    $padding = [System.Windows.Media.GeometryDrawing]::new([System.Windows.Media.Brushes]::Transparent, $null, [System.Windows.Media.RectangleGeometry]::new($rect))
    $group.Children.Add($padding)
    foreach ($path in $score.paths) {
        $geometry = [System.Windows.Media.Geometry]::Parse($path.d)
        if ($geometry -is [System.Windows.Media.PathGeometry]) { $geometry.FillRule = [System.Windows.Media.FillRule]::Nonzero }
        $fill = $null; $pen = $null
        if ($path.fill) { $fill = [System.Windows.Media.Brushes]::Black }
        if ($path.stroke) { $pen = [System.Windows.Media.Pen]::new([System.Windows.Media.Brushes]::Black, [double]$path.strokeWidth) }
        $group.Children.Add([System.Windows.Media.GeometryDrawing]::new($fill, $pen, $geometry))
    }
    $group.Transform = [System.Windows.Media.TranslateTransform]::new(-[double]$bounds[0], -[double]$bounds[1])
    $image = [System.Windows.Media.DrawingImage]::new($group)
    $image.Freeze()
    return $image
}

try {
    $created = $false
    if (-not $ValidateOnly -and -not $SelfTest) {
        $mutex = [System.Threading.Mutex]::new($true, 'Local\NoteCornerTrainer', [ref]$created)
        if (-not $created) { $mutex.Dispose(); return }
    }

    $data = Get-Content (Join-Path $here 'scores.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($data.version -lt 2 -or $data.scores.Count -ne 120) { throw '谱面资源不完整，请恢复 scores.json。' }
    $script:scores = @($data.scores | ForEach-Object {
        [pscustomobject]@{
            Clef = $_.clef; Key = $_.key; Duration = $_.duration; Name = $_.name
            ScoreId = "$($_.clef):$($_.key):$($_.duration)"; Image = (New-ScoreImage $_)
        }
    })
    if ($ValidateOnly) { Write-Output "Validated $($scores.Count) native vector scores"; return }

    $script:settings = @{ Interval = 4; Topmost = $true; Auto = $true; AlwaysShow = $false; Clef = '高音'; Size = '标准'; Left = 8.0; Top = 8.0 }
    if (Test-Path -LiteralPath $settingsPath) {
        try {
            $saved = Get-Content $settingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($saved.Interval -in @(2,4,6,10,15)) { $settings.Interval = [int]$saved.Interval }
            foreach ($key in @('Topmost','Auto','AlwaysShow')) { if ($saved.$key -is [bool]) { $settings[$key] = $saved.$key } }
            if ($saved.Size -in @('小','标准','大')) { $settings.Size = $saved.Size }
            if ($saved.Clef -in @('高音','低音','全部')) { $settings.Clef = $saved.Clef }
            foreach ($key in @('Left','Top')) {
                $number = 0.0
                if ([double]::TryParse([string]$saved.$key, [ref]$number) -and -not [double]::IsInfinity($number) -and -not [double]::IsNaN($number)) { $settings[$key] = $number }
            }
        } catch { Write-Warning '设置无法读取，已使用默认值。' }
    }

    $script:window = [System.Windows.Window]::new()
    $window.Title = '识谱悬浮窗 · do re mi'
    $window.WindowStyle = 'None'
    $window.ResizeMode = 'NoResize'
    $window.AllowsTransparency = $true
    $window.Background = [System.Windows.Media.Brushes]::Transparent
    $window.Topmost = $settings.Topmost
    $window.WindowStartupLocation = 'Manual'
    $window.UseLayoutRounding = $true
    $window.SnapsToDevicePixels = $true

    $border = [System.Windows.Controls.Border]::new()
    $border.Background = [System.Windows.Media.Brushes]::White
    $border.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#dddddd')
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.CornerRadius = [System.Windows.CornerRadius]::new(6)
    $border.ToolTip = '拖动移动 · 单击看唱名 · 空格换题 · 右键设置'
    $window.Content = $border
    $grid = [System.Windows.Controls.Grid]::new()
    $grid.RowDefinitions.Add([System.Windows.Controls.RowDefinition]::new())
    $answerRow = [System.Windows.Controls.RowDefinition]::new(); $answerRow.Height = [System.Windows.GridLength]::new(16)
    $grid.RowDefinitions.Add($answerRow)
    $border.Child = $grid
    $script:scoreImage = [System.Windows.Controls.Image]::new()
    $scoreImage.Margin = [System.Windows.Thickness]::new(4,4,4,0)
    $scoreImage.Stretch = 'Uniform'
    $scoreImage.IsHitTestVisible = $false
    $grid.Children.Add($scoreImage) | Out-Null
    $script:answer = [System.Windows.Controls.TextBlock]::new()
    $answer.HorizontalAlignment = 'Center'; $answer.VerticalAlignment = 'Center'
    $answer.FontSize = 12; $answer.FontWeight = 'SemiBold'; $answer.Visibility = 'Hidden'
    $answer.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#555555')
    $answer.IsHitTestVisible = $false
    [System.Windows.Controls.Grid]::SetRow($answer, 1)
    $grid.Children.Add($answer) | Out-Null
    $script:randomSource = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $script:currentScoreId = ''; $script:answerVisible = $false
    $script:timer = [System.Windows.Threading.DispatcherTimer]::new()
    $script:menu = [System.Windows.Controls.ContextMenu]::new()
    $window.ContextMenu = $menu

    function Save-Settings {
        if ($SelfTest) { return }
        $settings.Left = $window.Left; $settings.Top = $window.Top
        try { $settings | ConvertTo-Json | Set-Content -LiteralPath $settingsPath -Encoding UTF8 } catch { Write-Warning '设置保存失败。' }
    }
    function Update-Answer {
        if ($settings.AlwaysShow -or $script:answerVisible) { $answer.Visibility = 'Visible' } else { $answer.Visibility = 'Hidden' }
    }
    function Toggle-Answer {
        $script:answerVisible = -not $script:answerVisible
        Update-Answer
    }
    function Get-ActiveScores {
        if ($settings.Clef -eq '高音') { return @($scores | Where-Object { $_.Clef -eq 'treble' }) }
        if ($settings.Clef -eq '低音') { return @($scores | Where-Object { $_.Clef -eq 'bass' }) }
        return @($scores)
    }
    function Get-RandomIndex([int]$count) {
        if ($count -lt 1) { throw 'No active scores' }
        $bytes = [byte[]]::new(4)
        $range = [uint64]4294967296
        $limit = $range - ($range % [uint64]$count)
        do {
            $script:randomSource.GetBytes($bytes)
            $value = [uint64][BitConverter]::ToUInt32($bytes, 0)
        } while ($value -ge $limit)
        return [int]($value % [uint64]$count)
    }
    function Next-Note {
        $pool = @(Get-ActiveScores)
        # 独立等概率抽样，允许重复；拒绝采样避免取模偏差，不使用固定轮换序列。
        $selected = $pool[(Get-RandomIndex $pool.Count)]
        $script:currentScoreId = $selected.ScoreId
        $scoreImage.Source = $selected.Image
        $answer.Text = $selected.Name
        $script:answerVisible = $false
        Update-Answer
    }
    function Sync-Timer {
        $timer.Stop()
        $timer.Interval = [TimeSpan]::FromSeconds($settings.Interval)
        if ($settings.Auto -and $window.IsVisible -and -not $menu.IsOpen) { $timer.Start() }
    }
    function Set-WindowSize {
        $sizes = @{ '小' = @(96,88); '标准' = @(112,104); '大' = @(144,128) }
        $window.Width = $sizes[$settings.Size][0]; $window.Height = $sizes[$settings.Size][1]
        # WPF使用逻辑像素；虚拟屏幕边界同样以WPF逻辑坐标为准。
        $left = [System.Windows.SystemParameters]::VirtualScreenLeft
        $top = [System.Windows.SystemParameters]::VirtualScreenTop
        $right = $left + [System.Windows.SystemParameters]::VirtualScreenWidth
        $bottom = $top + [System.Windows.SystemParameters]::VirtualScreenHeight
        $window.Left = [Math]::Max($left, [Math]::Min([double]$settings.Left, $right - $window.Width))
        $window.Top = [Math]::Max($top, [Math]::Min([double]$settings.Top, $bottom - $window.Height))
    }
    function Add-MenuItem($parent, [string]$text) {
        $item = [System.Windows.Controls.MenuItem]::new(); $item.Header = $text
        $parent.Items.Add($item) | Out-Null
        return $item
    }
    $next = Add-MenuItem $menu '下一题（空格）'; $next.Add_Click({ Next-Note; Sync-Timer })
    $reveal = Add-MenuItem $menu '显示 / 隐藏唱名'; $reveal.Add_Click({ Toggle-Answer })
    $menu.Items.Add([System.Windows.Controls.Separator]::new()) | Out-Null
    $auto = Add-MenuItem $menu '自动换题'; $auto.IsCheckable = $true; $auto.IsChecked = $settings.Auto
    $auto.Add_Click({ param($sender,$eventArgs) $settings.Auto = [bool]$sender.IsChecked; Sync-Timer; Save-Settings })
    $pin = Add-MenuItem $menu '窗口置顶'; $pin.IsCheckable = $true; $pin.IsChecked = $settings.Topmost
    $pin.Add_Click({ param($sender,$eventArgs) $settings.Topmost = [bool]$sender.IsChecked; $window.Topmost = $settings.Topmost; Save-Settings })
    $always = Add-MenuItem $menu '始终显示唱名'; $always.IsCheckable = $true; $always.IsChecked = $settings.AlwaysShow
    $always.Add_Click({ param($sender,$eventArgs) $settings.AlwaysShow = [bool]$sender.IsChecked; Update-Answer; Save-Settings })
    $clefMenu = Add-MenuItem $menu '练习谱号'; $script:clefItems = @()
    foreach ($pair in @([pscustomobject]@{ Label = '高音谱号'; Value = '高音' }, [pscustomobject]@{ Label = '低音谱号'; Value = '低音' }, [pscustomobject]@{ Label = '高音 + 低音'; Value = '全部' })) {
        $item = Add-MenuItem $clefMenu $pair.Label; $item.IsCheckable = $true; $item.Tag = $pair.Value; $item.IsChecked = $settings.Clef -eq $pair.Value
        $item.Add_Click({ param($sender,$eventArgs)
            $settings.Clef = [string]$sender.Tag
            foreach ($entry in $script:clefItems) { $entry.IsChecked = [string]$entry.Tag -eq $settings.Clef }
            Next-Note; Sync-Timer; Save-Settings
        }); $script:clefItems += $item
    }
    $intervalMenu = Add-MenuItem $menu '换题间隔'
    $script:intervalItems = @()
    foreach ($seconds in @(2,4,6,10,15)) {
        $item = Add-MenuItem $intervalMenu "$seconds 秒"; $item.IsCheckable = $true; $item.Tag = $seconds; $item.IsChecked = $settings.Interval -eq $seconds
        $item.Add_Click({ param($sender,$eventArgs)
            $settings.Interval = [int]$sender.Tag
            foreach ($entry in $script:intervalItems) { $entry.IsChecked = [int]$entry.Tag -eq $settings.Interval }
            Sync-Timer; Save-Settings
        }); $script:intervalItems += $item
    }
    $sizeMenu = Add-MenuItem $menu '窗口大小'; $script:sizeItems = @()
    foreach ($name in @('小','标准','大')) {
        $item = Add-MenuItem $sizeMenu $name; $item.IsCheckable = $true; $item.Tag = $name; $item.IsChecked = $settings.Size -eq $name
        $item.Add_Click({ param($sender,$eventArgs)
            $settings.Size = [string]$sender.Tag; $settings.Left = $window.Left; $settings.Top = $window.Top
            foreach ($entry in $script:sizeItems) { $entry.IsChecked = [string]$entry.Tag -eq $settings.Size }
            Set-WindowSize; Save-Settings
        }); $script:sizeItems += $item
    }
    $menu.Items.Add([System.Windows.Controls.Separator]::new()) | Out-Null
    $quit = Add-MenuItem $menu '退出'; $quit.Add_Click({ $window.Close() })
    $menu.Add_Opened({ $timer.Stop() })
    $menu.Add_Closed({ Sync-Timer })
    $timer.Add_Tick({ Next-Note })
    $window.Add_Loaded({ Sync-Timer })
    $window.Add_KeyDown({ param($sender,$eventArgs)
        if ($eventArgs.Key -eq 'Space') { Next-Note; Sync-Timer; $eventArgs.Handled = $true }
        elseif ($eventArgs.Key -eq 'Return') { Toggle-Answer; $eventArgs.Handled = $true }
    })
    $script:mouseStart = $null; $script:dragged = $false
    $window.Add_MouseLeftButtonDown({ param($sender,$eventArgs)
        $script:mouseStart = $window.PointToScreen($eventArgs.GetPosition($window)); $script:dragged = $false
    })
    $window.Add_MouseMove({ param($sender,$eventArgs)
        if ($script:mouseStart -and $eventArgs.LeftButton -eq 'Pressed' -and -not $script:dragged) {
            $point = $window.PointToScreen($eventArgs.GetPosition($window))
            if ([Math]::Abs($point.X - $script:mouseStart.X) + [Math]::Abs($point.Y - $script:mouseStart.Y) -gt 4) {
                $script:dragged = $true
                try { $window.DragMove(); Save-Settings } catch [System.InvalidOperationException] { }
            }
        }
    })
    $window.Add_MouseLeftButtonUp({
        if (-not $script:dragged) { Toggle-Answer }
        $script:mouseStart = $null
    })
    $window.Add_Closed({ $timer.Stop(); Save-Settings })
    Set-WindowSize
    Next-Note
    if ($SelfTest) {
        Next-Note
        if (-not $scoreImage.Source -or $script:currentScoreId -notin @((Get-ActiveScores).ScoreId)) { throw 'Next-note check failed' }
        $script:answerVisible = $true; Update-Answer
        if ($answer.Visibility -ne 'Visible' -or $answer.Text -notin @('do','re','mi','fa','sol','la','si')) { throw 'Solfege check failed' }
        foreach ($value in @($false,$true)) {
            $pin.IsChecked = $value
            $pin.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
            if ($window.Topmost -ne $value) { throw 'Pin check failed' }
        }
        $entry = $intervalItems | Where-Object { $_.Tag -eq 10 }
        $entry.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
        if ($timer.Interval.TotalSeconds -ne 10) { throw 'Interval check failed' }
        $entry = $sizeItems | Where-Object { $_.Tag -eq '标准' }
        $entry.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
        if ($window.Width -ne 112 -or $window.Height -ne 104) { throw 'Window-size check failed' }
        foreach ($mode in @('高音','低音','全部')) {
            $settings.Clef = $mode
            $pool = @(Get-ActiveScores)
            $expected = if ($mode -eq '全部') { 120 } else { 60 }
            if ($pool.Count -ne $expected -or @($pool.ScoreId | Select-Object -Unique).Count -ne $expected) { throw 'Active score pool check failed' }
            for ($i = 0; $i -lt 100; $i++) {
                $index = Get-RandomIndex $pool.Count
                if ($index -lt 0 -or $index -ge $pool.Count) { throw 'Random index check failed' }
            }
        }
        $entry = $clefItems | Where-Object { $_.Tag -eq '低音' }
        $entry.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
        if ($settings.Clef -ne '低音') { throw 'Clef check failed' }
        $quit.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.MenuItem]::ClickEvent))
        Write-Output 'PASS: native scores, solfege, next note, pin/unpin, interval, compact size and exit'
    } else { $window.ShowDialog() | Out-Null }
} catch {
    if ($ValidateOnly -or $SelfTest) { throw }
    [System.Windows.MessageBox]::Show("识谱悬浮窗启动失败：`n$($_.Exception.Message)", '识谱悬浮窗') | Out-Null
    exit 1
} finally {
    if ($script:randomSource) { $script:randomSource.Dispose() }
    if ($mutex -and $created) { $mutex.ReleaseMutex(); $mutex.Dispose() }
}
