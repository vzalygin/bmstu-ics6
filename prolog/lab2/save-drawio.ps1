param(
    [object[]]$Nodes,
    [object[]]$Edges,
    [object[]]$Labels,
    [int]$Width,
    [int]$Height,
    [string]$Assets
)
$ErrorActionPreference = 'Stop'
$document = New-Object System.Xml.XmlDocument
$document.LoadXml('<mxfile host="app.diagrams.net"><diagram id="constantine" name="Карта Константайна"><mxGraphModel grid="1" gridSize="10" guides="1" connect="1" arrows="1" page="1" pageScale="1" pageWidth="2400" pageHeight="1580" math="0" shadow="0"><root><mxCell id="0"/><mxCell id="1" parent="0"/></root></mxGraphModel></diagram></mxfile>')
$model = $document.mxfile.diagram.mxGraphModel
$model.SetAttribute('pageWidth', [string]$Width)
$model.SetAttribute('pageHeight', [string]$Height)
$root = $model.root
$baseStyle = 'html=0;fontFamily=Times New Roman;fontColor=#000000;strokeColor=#000000;strokeWidth=2.2;'

function Number([double]$Value) {
    $Value.ToString('0.####', [Globalization.CultureInfo]::InvariantCulture)
}
function Cell([string]$Id, [string]$Text, [string]$Style, [string]$Kind) {
    $cell = $document.CreateElement('mxCell')
    $cell.SetAttribute('id', $Id)
    $cell.SetAttribute('value', $Text)
    $cell.SetAttribute('style', $Style)
    $cell.SetAttribute('parent', '1')
    $cell.SetAttribute($Kind, '1')
    [void]$root.AppendChild($cell)
    return $cell
}
function Geometry($Cell, [double]$X, [double]$Y, [double]$W, [double]$H) {
    $geometry = $document.CreateElement('mxGeometry')
    foreach ($pair in @(@('x',$X), @('y',$Y), @('width',$W), @('height',$H))) {
        $geometry.SetAttribute($pair[0], (Number $pair[1]))
    }
    $geometry.SetAttribute('as', 'geometry')
    [void]$Cell.AppendChild($geometry)
}
function Point([double]$X, [double]$Y, [string]$As='') {
    $point = $document.CreateElement('mxPoint')
    $point.SetAttribute('x', (Number $X))
    $point.SetAttribute('y', (Number $Y))
    if ($As) { $point.SetAttribute('as', $As) }
    return $point
}
function FindNode([double]$X, [double]$Y) {
    foreach ($node in $Nodes) {
        $rx = ($X-$node.X)/$node.W
        $ry = ($Y-$node.Y)/$node.H
        if ($node.Store) {
            $distance = [Math]::Pow(2*$rx-1,2) + [Math]::Pow(2*$ry-1,2)
            $onBorder = [Math]::Abs($distance-1) -lt 0.08
        } else {
            $onBorder = $rx -ge 0 -and $rx -le 1 -and $ry -ge 0 -and $ry -le 1 -and (
                [Math]::Abs($rx) -lt 0.001 -or [Math]::Abs($rx-1) -lt 0.001 -or
                [Math]::Abs($ry) -lt 0.001 -or [Math]::Abs($ry-1) -lt 0.001)
        }
        if ($onBorder) { return $node }
    }
}

foreach ($node in $Nodes) {
    $shape = if ($node.Store) { 'ellipse;' } else { 'rounded=0;' }
    $cell = Cell $node.Id $node.Text ($baseStyle+$shape+'fillColor=#ffffff;fontSize=44;align=center;verticalAlign=middle;whiteSpace=wrap;spacing=0;') 'vertex'
    Geometry $cell $node.X $node.Y $node.W $node.H
}
$index = 0
foreach ($edge in $Edges) {
    $points = $edge.Points
    $last = $points.Count-2
    $endArrow = if ($edge.Arrow) { 'classic' } else { 'none' }
    $filled = if ($edge.Control) { '1' } else { '0' }
    $style = $baseStyle+'edgeStyle=none;rounded=0;endArrow='+$endArrow+';endFill=1;endSize=16;startArrow='+$edge.StartMarker+';startSize=16;startFill='+$filled+';'
    if ($edge.Curved) { $style += 'curved=1;' }
    $cell = Cell ('edge'+$index) '' $style 'edge'
    $geometry = $document.CreateElement('mxGeometry')
    $geometry.SetAttribute('relative', '1')
    $geometry.SetAttribute('as', 'geometry')
    [void]$geometry.AppendChild((Point $points[0] $points[1] 'sourcePoint'))
    [void]$geometry.AppendChild((Point $points[$last] $points[$last+1] 'targetPoint'))
    if ($points.Count -gt 4) {
        $waypoints = $document.CreateElement('Array')
        $waypoints.SetAttribute('as', 'points')
        for ($i=2; $i -lt $last; $i+=2) {
            [void]$waypoints.AppendChild((Point $points[$i] $points[$i+1]))
        }
        [void]$geometry.AppendChild($waypoints)
    }
    # Main connections follow their blocks when a block is moved.
    if ($edge.StartMarker -eq 'none') {
        foreach ($end in @(@('source','exit',0), @('target','entry',$last))) {
            $offset = [int]$end[2]
            $node = FindNode $points[$offset] $points[$offset+1]
            if ($node) {
                $cell.SetAttribute($end[0], $node.Id)
                $style += $end[1]+'X='+(Number (($points[$offset]-$node.X)/$node.W))+';'
                $style += $end[1]+'Y='+(Number (($points[$offset+1]-$node.Y)/$node.H))+';'
                $style += $end[1]+'Perimeter=0;'
            }
        }
        $cell.SetAttribute('style', $style)
    }
    [void]$cell.AppendChild($geometry)
    $index++
}
$index = 0
Add-Type -AssemblyName System.Drawing
$measureBitmap = New-Object System.Drawing.Bitmap 1,1
$measureGraphics = [System.Drawing.Graphics]::FromImage($measureBitmap)
foreach ($label in $Labels) {
    $style = 'shape=text;html=0;strokeColor=none;fillColor=none;fontFamily=Times New Roman;fontColor=#000000;align=left;verticalAlign=top;spacing=0;overflow=visible;fontSize='+$label.Size+';'
    $cell = Cell ('label'+$index) $label.Text $style 'vertex'
    $font = New-Object System.Drawing.Font 'Times New Roman',$label.Size,([System.Drawing.FontStyle]::Regular),([System.Drawing.GraphicsUnit]::Pixel)
    $labelWidth = [Math]::Ceiling($measureGraphics.MeasureString($label.Text,$font).Width)+8
    $font.Dispose()
    Geometry $cell $label.X $label.Y $labelWidth (($label.Text -split "`n").Count*($label.Size+7))
    $index++
}
$measureGraphics.Dispose()
$measureBitmap.Dispose()
$settings = New-Object System.Xml.XmlWriterSettings
$settings.Indent = $true
$settings.Encoding = New-Object System.Text.UTF8Encoding($false)
$writer = [System.Xml.XmlWriter]::Create((Join-Path $Assets 'constantine.drawio'), $settings)
try { $document.Save($writer) } finally { $writer.Dispose() }

# The SVG remains a viewable image and also carries the editable diagram.
$svg = New-Object System.Xml.XmlDocument
$svg.Load((Join-Path $Assets 'constantine.svg'))
$svg.DocumentElement.SetAttribute('content', $document.OuterXml)
$svg.Save((Join-Path $Assets 'constantine.drawio.svg'))
Write-Host 'Saved report-assets\constantine.drawio and constantine.drawio.svg'
