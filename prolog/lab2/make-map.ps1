$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$assets = Join-Path $PSScriptRoot 'report-assets'
New-Item -ItemType Directory -Path $assets -Force | Out-Null
$width = 2400; $height = 1580
$bitmap = New-Object System.Drawing.Bitmap $width,$height
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.Clear([System.Drawing.Color]::White)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::Black),2.2
$arrowPen = New-Object System.Drawing.Pen ([System.Drawing.Color]::Black),2.2
$arrowCap = New-Object System.Drawing.Drawing2D.AdjustableArrowCap 7,9,$true
$arrowPen.CustomEndCap = $arrowCap
$svg = New-Object 'System.Collections.Generic.List[string]'
$mapNodes = New-Object 'System.Collections.Generic.List[object]'
$mapEdges = New-Object 'System.Collections.Generic.List[object]'
$mapLabels = New-Object 'System.Collections.Generic.List[object]'
$svg.Add('<svg xmlns="http://www.w3.org/2000/svg" width="2400" height="1580" viewBox="0 0 2400 1580"><rect width="2400" height="1580" fill="white"/><defs><marker id="arrow" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0 0 L10 4 L0 8 Z" fill="black"/></marker></defs><g fill="none" stroke="black" stroke-width="2.2">')
function Label([double]$X,[double]$Y,[string]$Text,[double]$Size=42,[string]$Align='start',[bool]$Editable=$true) {
    if ($Editable) {
        $mapLabels.Add([pscustomobject]@{ X=$X; Y=$Y; Text=$Text; Size=$Size; Align=$Align })
    }
    $font = New-Object System.Drawing.Font 'Times New Roman',$Size,([System.Drawing.FontStyle]::Regular),([System.Drawing.GraphicsUnit]::Pixel)
    $index=0
    foreach($line in ($Text -split "`n")) {
        $left=$X
        if($Align -eq 'middle') { $left -= $graphics.MeasureString($line,$font).Width / 2 }
        $top=$Y+$index*($Size+7)
        $graphics.DrawString($line,$font,[System.Drawing.Brushes]::Black,[single]$left,[single]$top)
        $safe=[System.Security.SecurityElement]::Escape($line)
        $svg.Add('<text x="'+$X+'" y="'+($top+$Size*0.86)+'" text-anchor="'+$Align+'" fill="black" stroke="none" font-family="Times New Roman" font-size="'+$Size+'">'+$safe+'</text>')
        $index++
    }
    $font.Dispose()
}
function Node([double]$X,[double]$Y,[double]$W,[double]$H,[string]$Text,[bool]$Store=$false) {
    $mapNodes.Add([pscustomobject]@{ Id=('node'+$mapNodes.Count); X=$X; Y=$Y; W=$W; H=$H; Text=$Text; Store=$Store })
    if($Store) {
        $graphics.DrawEllipse($pen,[single]$X,[single]$Y,[single]$W,[single]$H)
        $svg.Add('<ellipse cx="'+($X+$W/2)+'" cy="'+($Y+$H/2)+'" rx="'+($W/2)+'" ry="'+($H/2)+'"/>')
    } else {
        $graphics.DrawRectangle($pen,[single]$X,[single]$Y,[single]$W,[single]$H)
        $svg.Add('<rect x="'+$X+'" y="'+$Y+'" width="'+$W+'" height="'+$H+'"/>')
    }
    $count=($Text -split "`n").Count
    Label ($X+$W/2) ($Y+($H-$count*51)/2-2) $Text 44 'middle' $false
}
function Line([double[]]$Points,[bool]$Arrow=$true,[string]$StartMarker='none',[bool]$Control=$false) {
    $mapEdges.Add([pscustomobject]@{ Points=$Points; Arrow=$Arrow; StartMarker=$StartMarker; Control=$Control; Curved=$false })
    $pairs = New-Object 'System.Collections.Generic.List[System.Drawing.PointF]'
    $coordinates = New-Object 'System.Collections.Generic.List[string]'
    for($i=0;$i -lt $Points.Count;$i+=2) {
        $pairs.Add((New-Object System.Drawing.PointF ([single]$Points[$i]),([single]$Points[$i+1])))
        $coordinates.Add(($Points[$i].ToString([Globalization.CultureInfo]::InvariantCulture)+','+$Points[$i+1].ToString([Globalization.CultureInfo]::InvariantCulture)))
    }
    $linePen=if($Arrow){$arrowPen}else{$pen}
    $graphics.DrawLines($linePen,$pairs.ToArray())
    $marker=if($Arrow){' marker-end="url(#arrow)"'}else{''}
    $svg.Add('<polyline points="'+($coordinates -join ' ')+'"'+$marker+'/>')
}
function Couple([double]$X1,[double]$Y1,[double]$X2,[double]$Y2,[string]$Text,[double]$TX,[double]$TY,[bool]$Control=$false) {
    Line @($X1,$Y1,$X2,$Y2) $true 'oval' $Control
    $brush=if($Control){[System.Drawing.Brushes]::Black}else{[System.Drawing.Brushes]::White}
    $graphics.FillEllipse($brush,[single]($X1-8),[single]($Y1-8),16,16)
    $graphics.DrawEllipse($pen,[single]($X1-8),[single]($Y1-8),16,16)
    $fill=if($Control){'black'}else{'white'}
    $svg.Add('<circle cx="'+$X1+'" cy="'+$Y1+'" r="8" fill="'+$fill+'"/>')
    Label $TX $TY $Text 40
}
function Loop([double]$X,[double]$Y,[string]$Text) {
    $mapEdges.Add([pscustomobject]@{ Points=@($X,$Y,($X+90),($Y-10),($X+90),($Y+70),$X,($Y+60)); Arrow=$true; StartMarker='none'; Control=$false; Curved=$true })
    $graphics.DrawBezier($arrowPen,[single]$X,[single]$Y,[single]($X+90),[single]($Y-10),[single]($X+90),[single]($Y+70),[single]$X,[single]($Y+60))
    $svg.Add('<path d="M'+$X+' '+$Y+' C'+($X+90)+' '+($Y-10)+' '+($X+90)+' '+($Y+70)+' '+$X+' '+($Y+60)+'" marker-end="url(#arrow)"/>')
    Label ($X+95) ($Y+10) $Text 44
}

# Только собственные предикаты и факты из main.pro.
Line @(1000,150,275,300)
Line @(1090,150,1025,300)
Line @(1200,150,1845,300)
Line @(275,400,275,650) $false
Line @(900,400,745,620) $false
Line @(1150,400,1240,680)
Line @(990,400,990,1120,1070,1211) $false
Line @(1670,400,1670,940)
Line @(2040,400,1960,620) $false
Line @(1690,1040,1400,1209) $false

Couple 550 260 700 220 'База загружена' 330 175 $true
Couple 1110 210 1050 270 'Номер 1' 820 225
Couple 220 600 220 490 "Файл`nбазы" 70 480
Couple 700 580 800 440 "Номер,`nтекст" 530 450
Couple 1310 600 1240 460 "Ответ`n1/0" 1370 480 $true
Couple 930 880 930 980 "Номер,`nответ" 730 885
Couple 2100 585 2060 470 "Номер,`nтекст" 2160 480
Couple 1740 900 1740 790 "Признак`nистинности" 1770 780 $true
Couple 1520 1170 1600 1085 "Номер,`nответ" 1640 1105

Node 880 50 400 100 'run'
Node 100 300 350 100 'load'
Node 850 300 350 100 'ask'
Node 1620 300 450 100 'showResults'
Node 70 650 410 130 'dbfile.txt' $true
Node 520 620 430 130 "symptom(integer,`nstring)" $true
Node 1040 680 400 100 'readAnswer'
Node 1750 620 420 140 "conclusion`n(integer, string)" $true
Node 1550 940 400 100 'has'
Node 910 1200 670 150 'answer(integer, integer)' $true
Loop 1200 325 'R!'
Loop 1440 705 'R'
Loop 1950 965 'R!'
Loop 2070 325 'B'

Label 70 1380 '○ — данные; ● — управляющий признак.' 40
Label 70 1440 'R — рекурсия; ! — отсечение;' 40
Label 70 1500 'B — перебор заключений.' 40
$svg.Add('</g></svg>')
$bitmap.Save((Join-Path $assets 'constantine.png'),[System.Drawing.Imaging.ImageFormat]::Png)
[System.IO.File]::WriteAllText((Join-Path $assets 'constantine.svg'),($svg -join "`n"),(New-Object System.Text.UTF8Encoding($false)))
& (Join-Path $PSScriptRoot 'save-drawio.ps1') -Nodes $mapNodes.ToArray() -Edges $mapEdges.ToArray() -Labels $mapLabels.ToArray() -Width $width -Height $height -Assets $assets
$graphics.Dispose(); $bitmap.Dispose(); $pen.Dispose(); $arrowPen.Dispose(); $arrowCap.Dispose()
Write-Host 'Saved report-assets\constantine.png and constantine.svg'
