param([string]$ReportName = 'ЛР2 Отчет Залыгин ВК ИУ6-11М.docx')
$ErrorActionPreference = 'Stop'
$path = Join-Path $PSScriptRoot $ReportName
$pdf = [System.IO.Path]::ChangeExtension($path,'.pdf')
$word = $null
$document = $null
try {
    $word = New-Object -ComObject Word.Application
    $word.Visible = $false
    $word.DisplayAlerts = 0
    $document = $word.Documents.Open($path,$false,$false)
    $document.Repaginate()
    $document.Save()
    $document.ExportAsFixedFormat($pdf,17)
    Write-Host ('Pages: ' + $document.ComputeStatistics(2))
    Write-Host $pdf
} finally {
    if($null -ne $document) { $document.Close(0); [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($document) }
    if($null -ne $word) { $word.Quit(); [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) }
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}
