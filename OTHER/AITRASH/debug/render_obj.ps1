Add-Type -AssemblyName System.Drawing

$dir = 'C:\Users\Woowz11\AppData\Local\Temp\opencode\woowz\meshes'
New-Item -ItemType Directory -Force $dir | Out-Null
$base = 'https://raw.githubusercontent.com/Woowz11/Woowzcore-very-very-very-old/main/src/main/resources/assets/meshes/'
$names = @('131.obj','test2.obj','test3.obj','test4.obj','neyznaha.obj','arrow.obj','test5.fbx','point.fbx','skysphere.fbx')
foreach ($n in $names) {
    $p = Join-Path $dir $n
    if (-not (Test-Path $p)) {
        Invoke-WebRequest -Uri ($base + $n) -OutFile $p -UseBasicParsing
    }
}

function Render-Obj($path, $out, $maxFaces) {
    $verts = New-Object System.Collections.Generic.List[object]
    $faces = New-Object System.Collections.Generic.List[object]
    $ln = 0
    foreach ($line in [System.IO.File]::ReadLines($path)) {
        $ln++
        if ($line.Length -lt 2) { continue }
        if ($line[0] -eq 'v' -and $line[1] -eq ' ') {
            $p = $line.Trim().Split([char[]]@(' ', "`t"), [System.StringSplitOptions]::RemoveEmptyEntries)
            if ($p.Count -ge 4) {
                $x = 0.0; $y = 0.0; $z = 0.0
                $ci = [System.Globalization.CultureInfo]::InvariantCulture
                $ns = [System.Globalization.NumberStyles]::Float
                if ([double]::TryParse($p[1], $ns, $ci, [ref]$x) -and [double]::TryParse($p[2], $ns, $ci, [ref]$y) -and [double]::TryParse($p[3], $ns, $ci, [ref]$z)) {
                    $verts.Add([pscustomobject]@{ x = $x; y = $y; z = $z })
                }
            }
        }
        elseif ($line[0] -eq 'f' -and $line[1] -eq ' ') {
            $p = $line.Trim().Split([char[]]@(' ', "`t"), [System.StringSplitOptions]::RemoveEmptyEntries)
            $idx = New-Object System.Collections.Generic.List[int]
            for ($i = 1; $i -lt $p.Count; $i++) {
                $tok = $p[$i].Split('/')[0]
                $vi = 0
                if ([int]::TryParse($tok, [ref]$vi)) {
                    if ($vi -lt 0) { $vi = $verts.Count + $vi } else { $vi = $vi - 1 }
                    $idx.Add($vi)
                }
            }
            if ($idx.Count -ge 3) { $faces.Add($idx) }
        }
    }

    if ($verts.Count -eq 0) { return "$path : no vertices" }

    $minx = [double]::MaxValue; $miny = [double]::MaxValue; $minz = [double]::MaxValue
    $maxx = [double]::MinValue; $maxy = [double]::MinValue; $maxz = [double]::MinValue
    foreach ($v in $verts) {
        if ($v.x -lt $minx) { $minx = $v.x }; if ($v.x -gt $maxx) { $maxx = $v.x }
        if ($v.y -lt $miny) { $miny = $v.y }; if ($v.y -gt $maxy) { $maxy = $v.y }
        if ($v.z -lt $minz) { $minz = $v.z }; if ($v.z -gt $maxz) { $maxz = $v.z }
    }

    $views = @(
        @{ name = 'front'; ax = 'x'; ay = 'y' },
        @{ name = 'side';  ax = 'z'; ay = 'y' },
        @{ name = 'top';   ax = 'x'; ay = 'z' }
    )

    foreach ($view in $views) {
        $w = 420; $h = 420; $pad = 12
        $bmp = New-Object System.Drawing.Bitmap($w, $h)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::White)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None

        $amin = if ($view.ax -eq 'x') { $minx } elseif ($view.ax -eq 'y') { $miny } else { $minz }
        $amax = if ($view.ax -eq 'x') { $maxx } elseif ($view.ax -eq 'y') { $maxy } else { $maxz }
        $bmin = if ($view.ay -eq 'x') { $minx } elseif ($view.ay -eq 'y') { $miny } else { $minz }
        $bmax = if ($view.ay -eq 'x') { $maxx } elseif ($view.ay -eq 'y') { $maxy } else { $maxz }
        $sa = ($w - 2 * $pad) / [math]::Max($amax - $amin, 0.00001)
        $sb = ($h - 2 * $pad) / [math]::Max($bmax - $bmin, 0.00001)
        $s = [math]::Min($sa, $sb)
        $ox = ($w - ($amax - $amin) * $s) / 2 - $amin * $s
        $oy = ($h + ($bmax - $bmin) * $s) / 2 + $bmin * $s

        $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(70, 0, 0, 0), 1)
        $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(110, 90, 110, 140))
        $count = 0
        foreach ($f in $faces) {
            if ($maxFaces -gt 0 -and $count -ge $maxFaces) { break }
            $count++
            $pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
            foreach ($vi in $f) {
                if ($vi -lt 0 -or $vi -ge $verts.Count) { continue }
                $v = $verts[$vi]
                $a = if ($view.ax -eq 'x') { $v.x } elseif ($view.ax -eq 'y') { $v.y } else { $v.z }
                $b = if ($view.ay -eq 'x') { $v.x } elseif ($view.ay -eq 'y') { $v.y } else { $v.z }
                $px = [single]($ox + $a * $s)
                $py = [single]($oy - $b * $s)
                $pts.Add((New-Object System.Drawing.PointF($px, $py)))
            }
            if ($pts.Count -ge 3) {
                $g.FillPolygon($brush, $pts.ToArray())
                $g.DrawPolygon($pen, $pts.ToArray())
            }
        }

        $g.Dispose()
        $file = Join-Path $dir ($out + '_' + $view.name + '.png')
        $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
    }

    return ("{0}: v={1} f={2} size={3}x{4}x{5}" -f (Split-Path $path -Leaf), $verts.Count, $faces.Count, [math]::Round($maxx - $minx, 2), [math]::Round($maxy - $miny, 2), [math]::Round($maxz - $minz, 2))
}

$results = @()
$results += Render-Obj (Join-Path $dir '131.obj') 'obj131' 0
$results += Render-Obj (Join-Path $dir 'test2.obj') 'obj_test2' 0
$results += Render-Obj (Join-Path $dir 'test3.obj') 'obj_test3' 0
$results += Render-Obj (Join-Path $dir 'test4.obj') 'obj_test4' 0
$results += Render-Obj (Join-Path $dir 'neyznaha.obj') 'obj_neyn' 0
$results += Render-Obj (Join-Path $dir 'arrow.obj') 'obj_arrow' 0
$results | ForEach-Object { $_ }

foreach ($n in @('test5.fbx', 'point.fbx', 'skysphere.fbx')) {
    $p = Join-Path $dir $n
    $bytes = [System.IO.File]::ReadAllBytes($p)
    $head = [System.Text.Encoding]::ASCII.GetString($bytes, 0, [math]::Min(80, $bytes.Length))
    $isAscii = $head.StartsWith('; FBX')
    "$n bytes=$($bytes.Length) ascii=$isAscii head=$($head -replace '[^\x20-\x7E]', '.')"
}
