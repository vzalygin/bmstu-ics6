param([string]$PrologDir = 'C:\Program Files (x86)\Visual Prolog 7.5 PE')
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$objDir = Join-Path $root 'Obj'
$debDir = Join-Path $root 'Deb'
$exeDir = Join-Path $root 'Exe'
New-Item -ItemType Directory -Path $objDir,$debDir,$exeDir -Force | Out-Null
[System.IO.File]::WriteAllText((Join-Path $objDir 'resourceIdentifiers.i'), "interface resourceIdentifiers`nend interface resourceIdentifiers`n")

# Компилятор сообщает зависимости через #requires. Собираем только нужные пакеты.
$pending = New-Object 'System.Collections.Generic.Queue[string]'
$pending.Enqueue((Join-Path $root 'main.pack'))
$seen = @{}
$objects = New-Object 'System.Collections.Generic.List[string]'
$libraries = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
[void]$libraries.Add((Join-Path $PrologDir 'lib\win32.lib'))
$packages = New-Object 'System.Collections.Generic.List[string]'
while ($pending.Count -gt 0) {
    $package = $pending.Dequeue()
    if ($seen.ContainsKey($package)) { continue }
    $seen[$package] = $true
    $name = [System.IO.Path]::GetFileNameWithoutExtension($package)
    $response = Join-Path $objDir ($name + '.rsp')
    $options = @(
        ('/Include:"' + $root + '"'), ('/Include:"' + $PrologDir + '"'), ('/Include:"' + $objDir + '"'),
        ('/objectdir:"' + $objDir + '"'), ('/debugdir:"' + $debDir + '"'),
        '/debug:full', '/machine:x86', '/L:R', ('"' + $package + '"')
    )
    [System.IO.File]::WriteAllLines($response, $options, [System.Text.Encoding]::Default)
    Write-Host ('Compiling ' + $name)
    $output = & (Join-Path $PrologDir 'bin\vipCompiler.exe') ('@' + $response) 2>&1
    $output | Set-Content -LiteralPath (Join-Path $objDir ($name + '.log')) -Encoding UTF8
    if ($LASTEXITCODE -ne 0) { throw ($output -join "`n") }
    $objects.Add((Join-Path $objDir ($name + '.obj')))
    $packages.Add($package)
    foreach ($line in $output) {
        if ([string]$line -match '#requires "([^"]+)"') {
            $dependency = $Matches[1]
            $localPath = Join-Path $root $dependency
            if (Test-Path -LiteralPath $localPath) { $path = [System.IO.Path]::GetFullPath($localPath) }
            else { $path = [System.IO.Path]::GetFullPath((Join-Path $PrologDir $dependency)) }
            if ([System.IO.Path]::GetExtension($path) -eq '.pack') { $pending.Enqueue($path) }
            else { [void]$libraries.Add($path) }
        }
    }
}

$linkFile = Join-Path $objDir 'link.rsp'
$linkOptions = @('-machine:x86', '-stack:1048576', '-Entry:_VIPStartUp@0', '-d', '-TPE', '-SCUI', ('-o"' + (Join-Path $exeDir 'lab2.exe') + '"'))
$linkOptions += @($objects | ForEach-Object { '"' + $_ + '"' })
$linkOptions += @($libraries | Sort-Object | ForEach-Object { '"' + $_ + '"' })
[System.IO.File]::WriteAllLines($linkFile, $linkOptions, [System.Text.Encoding]::Default)
& (Join-Path $PrologDir 'bin\vipLink.exe') ('-F' + $linkFile)
if ($LASTEXITCODE -ne 0) { throw 'Link failed' }
foreach ($dll in @('vipKernel.dll','vipRun.dll')) {
    Copy-Item -LiteralPath (Join-Path $PrologDir ('bin\' + $dll)) -Destination $exeDir -Force
}

# Те же пакеты включаются в обычный проект IDE.
$items = @($packages) + @($libraries) + @((Join-Path $root 'main.manifest'),(Join-Path $root 'main.version'),(Join-Path $root 'ProjectIcon.ico'))
$itemXml = foreach ($item in ($items | Sort-Object -Unique)) {
    if ($item.StartsWith($PrologDir, [StringComparison]::OrdinalIgnoreCase)) { $relative = '$(ProDir)' + $item.Substring($PrologDir.Length).TrimStart('\') }
    else { $relative = $item.Substring($root.Length).TrimStart('\') }
    $resource = if ([System.IO.Path]::GetFileName($item) -eq 'ProjectIcon.ico') { ' resource_id="application_icon"' } else { '' }
    '    <item-map filename="' + [System.Security.SecurityElement]::Escape($relative) + '"' + $resource + ' />'
}
$projectXml = @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<projectData-map final_directory="Exe" debug_directory="Deb" intermediate_directory="Obj" pattern="Console application" rules="Console" version="6">
  <include_directory-list><include_directory>.</include_directory><include_directory>$(ProDir)</include_directory></include_directory-list>
  <item-set key="filename">
{0}
  </item-set>
  <setting-set key="target">
    <setting-map target="Win32"><var-list><var-map name="Target.Machine" value="x86" /></var-list></setting-map>
  </setting-set>
</projectData-map>
'@ -f ($itemXml -join "`n")
[System.IO.File]::WriteAllText((Join-Path $root 'lab2.vipprj'), $projectXml, (New-Object System.Text.UTF8Encoding($false)))
Write-Host 'Built Exe\lab2.exe'
