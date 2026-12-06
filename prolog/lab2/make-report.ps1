param([string]$ReportName = 'ЛР2 Отчет Залыгин ВК ИУ6-11М.docx')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
$root = $PSScriptRoot
$assets = Join-Path $root 'report-assets'
New-Item -ItemType Directory -Path $assets -Force | Out-Null
$reportPath = Join-Path $root $ReportName

& (Join-Path $root 'make-map.ps1')
$diagramPath = Join-Path $assets 'constantine.png'

# Копия домашки сохраняет титульный лист, таблицы, стили и формализацию.
$sourcePath = Join-Path $root '..\hw\hw.docx'
$source = [System.IO.File]::Open($sourcePath,'Open','Read',([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
try {
    $destination = [System.IO.File]::Create($reportPath)
    try { $source.CopyTo($destination) } finally { $destination.Dispose() }
} finally { $source.Dispose() }
$zip = [System.IO.Compression.ZipFile]::Open($reportPath,[System.IO.Compression.ZipArchiveMode]::Update)
function Read-Xml([string]$Name) {
    $reader = New-Object System.IO.StreamReader($zip.GetEntry($Name).Open())
    try { [xml]$value = $reader.ReadToEnd() } finally { $reader.Dispose() }
    return ,$value
}
function Write-Xml([string]$Name,[xml]$Value) {
    $zip.GetEntry($Name).Delete()
    $entry = $zip.CreateEntry($Name)
    $writer = New-Object System.IO.StreamWriter($entry.Open(),(New-Object System.Text.UTF8Encoding($false)))
    try { $Value.Save($writer) } finally { $writer.Dispose() }
}
try {
    $doc = Read-Xml 'word/document.xml'
    $ns = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
    $ns.AddNamespace('w','http://schemas.openxmlformats.org/wordprocessingml/2006/main')
    $body = $doc.SelectSingleNode('//w:body',$ns)
    $nodes = @($body.ChildNodes)
    $titleTexts = @($nodes[14].SelectNodes('.//w:t',$ns))
    $titleTexts[0].InnerText = 'по лабораторной работе № 2'
    for($i=1; $i -lt $titleTexts.Count; $i++) { $titleTexts[$i].InnerText = '' }
    $section = $body.SelectSingleNode('w:sectPr',$ns).CloneNode($true)
    for ($i=$nodes.Count-1; $i -ge 123; $i--) { [void]$body.RemoveChild($nodes[$i]) }
    foreach($text in $body.SelectNodes('.//w:t',$ns)) {
        if ($text.InnerText -eq 'по домашнему заданию № 1') { $text.InnerText = 'по лабораторной работе № 2' }
        if ($text.InnerText -eq 'Наличие хронической лейкемии:') { $text.InnerText = 'Наличие описанных симптомов хронической лейкемии:' }
    }
    function New-P([string]$Text,[string]$Kind='body',[bool]$NewPage=$false) {
        $safe = [System.Security.SecurityElement]::Escape($Text)
        $align = 'both'; $size = '28'; $family = 'Times New Roman'; $line = '360'; $indent = '709'; $extra = ''; $bold = ''
        if($Kind -eq 'heading') { $bold='<w:b/>'; $extra='<w:keepNext/>'; $align='left' }
        if($Kind -eq 'caption') { $align='center'; $indent='0'; $extra='<w:keepNext/>' }
        if($Kind -eq 'figure') { $align='center'; $indent='0' }
        if($Kind -eq 'intro') { $extra='<w:keepNext/>' }
        if($Kind -eq 'code') { $align='left'; $indent='0'; $family='Consolas'; $size='18'; $line='220' }
        if($NewPage) { $extra += '<w:pageBreakBefore/>' }
        $fragment = $doc.CreateDocumentFragment()
        $fragment.InnerXml = '<w:p xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:pPr>' + $extra + '<w:spacing w:after="0" w:line="' + $line + '" w:lineRule="auto"/><w:ind w:firstLine="' + $indent + '"/><w:jc w:val="' + $align + '"/></w:pPr><w:r><w:rPr><w:rFonts w:ascii="' + $family + '" w:hAnsi="' + $family + '" w:cs="' + $family + '"/>' + $bold + '<w:sz w:val="' + $size + '"/><w:szCs w:val="' + $size + '"/></w:rPr><w:t xml:space="preserve">' + $safe + '</w:t></w:r></w:p>'
        return ,$fragment.FirstChild
    }
    function Add-P([string]$Text,[string]$Kind='body',[bool]$NewPage=$false) { [void]$body.AppendChild((New-P $Text $Kind $NewPage)) }
    function Add-Code([string]$Text) { foreach($line in ($Text -split '\r?\n')) { Add-P $line 'code' } }
    [void]$body.InsertBefore((New-P 'Цель' 'heading'),$nodes[32])
    [void]$body.InsertBefore((New-P 'Приобретение навыков написания программ на языке Visual Prolog и реализации фрагмента экспертной системы на основе продукционных правил.'),$nodes[32])
    [void]$body.InsertBefore((New-P '- выполнить кодирование, тестирование и отладку программы, которая позволяет формировать заключение.'),$nodes[38])

    Add-P '6 База фактов' 'heading' $true
    Add-P 'Программа использует результаты формализации из домашней работы. Названия признаков F1–F19 и заключений F20–F26 хранятся в отдельном файле dbfile.txt. Предикат symptom(integer, string) задаёт номер и название признака; conclusion(integer, string) — номер и текст заключения. Ответы пользователя хранятся отдельно: answer(integer, integer), где второй аргумент равен 1 или 0.'
    Add-P 'База загружается с диска с помощью file::consult. Файл находится рядом с EXE и сохранён в UTF-16 LE с BOM. Правила R1–R8 записаны в основном файле программы. Такая организация сохраняет номера и смысл фактов домашней работы, используя единый формат записей для опроса и вывода.'
    Add-P 'Листинг 1 – Содержимое файла dbfile.txt' 'caption'
    Add-Code ([System.IO.File]::ReadAllText((Join-Path $root 'Exe\dbfile.txt')))

    Add-P '7 Структурная карта Константайна' 'heading' $true
    Add-P 'На рисунке 1 показаны связи собственных предикатов и фактов из main.pro с файлом базы dbfile.txt. Стрелки с кружками обозначают данные и управляющие признаки. Метки R и ! показывают рекурсию и отсечение, B — перебор заключений.'
    $imageEntry = $zip.CreateEntry('word/media/constantine.png')
    $stream = $imageEntry.Open()
    try { $bytes=[System.IO.File]::ReadAllBytes($diagramPath); $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
    $rels = Read-Xml 'word/_rels/document.xml.rels'
    $relationship = $rels.CreateElement('Relationship',$rels.DocumentElement.NamespaceURI)
    $relationship.SetAttribute('Id','rIdLab2Diagram')
    $relationship.SetAttribute('Type','http://schemas.openxmlformats.org/officeDocument/2006/relationships/image')
    $relationship.SetAttribute('Target','media/constantine.png')
    [void]$rels.DocumentElement.AppendChild($relationship)
    Write-Xml 'word/_rels/document.xml.rels' $rels
    $types = Read-Xml '[Content_Types].xml'
    if(-not ($types.DocumentElement.ChildNodes | Where-Object { $_.Extension -eq 'png' })) {
        $type=$types.CreateElement('Default',$types.DocumentElement.NamespaceURI)
        $type.SetAttribute('Extension','png'); $type.SetAttribute('ContentType','image/png')
        [void]$types.DocumentElement.AppendChild($type)
        Write-Xml '[Content_Types].xml' $types
    }
    $image = $doc.CreateDocumentFragment()
    $image.InnerXml = @'
<w:p xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:pPr><w:keepNext/><w:jc w:val="center"/></w:pPr><w:r><w:drawing><wp:inline xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" distT="0" distB="0" distL="0" distR="0"><wp:extent cx="5900000" cy="3884167"/><wp:docPr id="100" name="Структурная карта Константайна"/><a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr><pic:cNvPr id="100" name="constantine.png"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" r:embed="rIdLab2Diagram"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="5900000" cy="3884167"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>
'@
    $imageTemplate = $image.FirstChild.CloneNode($true)
    [void]$body.AppendChild($image)
    Add-P 'Рисунок 1 – Структурная карта Константайна' 'figure'

    Add-P '8 Программа' 'heading' $true
    Add-P 'Консольное приложение реализовано на Visual Prolog 7.5 Personal Edition. Весь прикладной код находится в main.pro. При опросе пользователь вводит 1 или 0; другой ввод приводит к повтору вопроса. Каждый ответ сохраняется динамическим фактом. Предикат has проверяет правила R1–R8, обращаясь к ответам и промежуточным заключениям. Используются логическое ИЛИ, унификация, рекурсия, отсечение, функция чтения ответа, if и foreach.'
    Add-P 'Правило R8 содержит дизъюнкцию, поэтому F26 может выводиться по одному признаку. Результат формулируется как наличие описанных симптомов. По R6 факт F19 может быть выведен из F18 независимо от исходного ответа на F19. Ответы пользователя при проверке правил не изменяются.'
    Add-P 'Листинг 2 – Код файла main.pro' 'caption'
    Add-Code ([System.IO.File]::ReadAllText((Join-Path $root 'main.pro')))

    Add-P '9 Результаты работы программы' 'heading' $true
    Add-P 'Программа собрана штатным компилятором Visual Prolog 7.5 для Win32. Проверены шесть сценариев. На рисунках 2–7 приведены изображения фрагментов фактического вывода программы; полные протоколы сохранены в каталоге report-assets. Уведомление Personal Edition подтверждается до начала опроса.'
    $cases = @(
        @('all-no','1. Все 19 ответов отрицательные.'),
        @('all-yes','2. Все 19 ответов положительные.'),
        @('only-f1','3. Положительный ответ дан только на F1 — периодические недомогания.'),
        @('only-f4','4. Положительный ответ дан только на F4 — бессонница.'),
        @('only-f18','5. Положительный ответ дан только на F18 — иммунитет ослаблен. Ответ на F19 отрицательный.'),
        @('invalid-input','6. Введены x, затем 2, затем пустая строка. После трёх повторных приглашений введены корректные отрицательные ответы.')
    )
    $figureNumber = 2
    foreach($case in $cases) {
        Add-P $case[1] 'intro'
        $transcript = [System.IO.File]::ReadAllText((Join-Path $assets ($case[0] + '.txt')))
        $start = $transcript.IndexOf('Заключения:')
        $end = $transcript.IndexOf('Нажмите Enter',$start)
        if($start -lt 0 -or $end -lt 0) { throw ('Invalid transcript: ' + $case[0]) }
        $resultText = $transcript.Substring($start,$end-$start).Trim()
        if($case[0] -eq 'invalid-input') {
            $promptStart = $transcript.IndexOf('F1.')
            $promptEnd = $transcript.IndexOf('F2.',$promptStart)
            $prompts = $transcript.Substring($promptStart,$promptEnd-$promptStart).Trim()
            $prompts = $prompts.Replace('Введите 1 или 0:',"`nВведите 1 или 0:")
            $resultText = $prompts + "`n`n" + $resultText
        }
        $resultLines = @($resultText -split '\r?\n')
        $imageWidth = 1280
        $imageHeight = 64 + $resultLines.Count * 36
        $resultImage = New-Object System.Drawing.Bitmap $imageWidth,$imageHeight
        $canvas = [System.Drawing.Graphics]::FromImage($resultImage)
        $canvas.Clear([System.Drawing.Color]::FromArgb(12,12,12))
        $canvas.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $consoleFont = New-Object System.Drawing.Font 'Consolas',24,([System.Drawing.FontStyle]::Regular),([System.Drawing.GraphicsUnit]::Pixel)
        for($lineIndex=0; $lineIndex -lt $resultLines.Count; $lineIndex++) {
            $canvas.DrawString($resultLines[$lineIndex],$consoleFont,[System.Drawing.Brushes]::White,32,(32+$lineIndex*36))
        }
        $imageName = $case[0] + '.png'
        $resultImage.Save((Join-Path $assets $imageName),[System.Drawing.Imaging.ImageFormat]::Png)
        $consoleFont.Dispose(); $canvas.Dispose(); $resultImage.Dispose()
        $entry = $zip.CreateEntry('word/media/' + $imageName)
        $stream = $entry.Open()
        try { $bytes=[System.IO.File]::ReadAllBytes((Join-Path $assets $imageName)); $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
        $rels = Read-Xml 'word/_rels/document.xml.rels'
        $relationship = $rels.CreateElement('Relationship',$rels.DocumentElement.NamespaceURI)
        $relId = 'rIdRun' + $figureNumber
        $relationship.SetAttribute('Id',$relId)
        $relationship.SetAttribute('Type','http://schemas.openxmlformats.org/officeDocument/2006/relationships/image')
        $relationship.SetAttribute('Target','media/' + $imageName)
        [void]$rels.DocumentElement.AppendChild($relationship)
        Write-Xml 'word/_rels/document.xml.rels' $rels
        $runImage = $imageTemplate.CloneNode($true)
        $imageNs = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
        $imageNs.AddNamespace('wp','http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing')
        $imageNs.AddNamespace('a','http://schemas.openxmlformats.org/drawingml/2006/main')
        $imageNs.AddNamespace('pic','http://schemas.openxmlformats.org/drawingml/2006/picture')
        $heightEmu = [string][int][Math]::Round(5900000 * $imageHeight / $imageWidth)
        $runImage.SelectSingleNode('.//wp:extent',$imageNs).SetAttribute('cy',$heightEmu)
        $runImage.SelectSingleNode('.//a:xfrm/a:ext',$imageNs).SetAttribute('cy',$heightEmu)
        $runImage.SelectSingleNode('.//a:blip',$imageNs).SetAttribute('embed','http://schemas.openxmlformats.org/officeDocument/2006/relationships',$relId) | Out-Null
        $runImage.SelectSingleNode('.//wp:docPr',$imageNs).SetAttribute('id',[string](100+$figureNumber))
        $runImage.SelectSingleNode('.//wp:docPr',$imageNs).SetAttribute('name',$imageName)
        $runImage.SelectSingleNode('.//pic:cNvPr',$imageNs).SetAttribute('id',[string](100+$figureNumber))
        $runImage.SelectSingleNode('.//pic:cNvPr',$imageNs).SetAttribute('name',$imageName)
        [void]$body.AppendChild($runImage)
        Add-P ('Рисунок ' + $figureNumber + ' – Результат работы программы') 'figure'
        $figureNumber++
        Add-P ''
    }
    $invalid = [System.IO.File]::ReadAllText((Join-Path $assets 'invalid-input.txt'))
    if([regex]::Matches($invalid,'Введите 1 или 0:').Count -ne 3) { throw 'Invalid input test is missing' }
    Add-P 'Во всех сценариях получены ожидаемые заключения. В пятом примере получены F25 и F26 по правилам R7 и R8. Отрицательный ответ пользователя на F19 не изменяется; правило R6 сохранено в предикате has.'

    Add-P 'Вывод' 'heading'
    Add-P 'В ходе лабораторной работы на основе формализации домашнего задания создан фрагмент экспертной системы на языке Visual Prolog. Реализованы загрузка отдельной базы фактов, последовательный опрос, сохранение ответов и проверка восьми продукционных правил. Использованы динамические факты, унификация, логическое ИЛИ, рекурсия, отсечение, функции, условная конструкция if и цикл foreach. Проверка шести сценариев подтвердила соответствие программы правилам R1–R8.'
    [void]$body.AppendChild($section)
    Write-Xml 'word/document.xml' $doc
} finally { $zip.Dispose() }
Write-Host $reportPath
