$ErrorActionPreference = 'Stop'
$exePath = Join-Path $PSScriptRoot 'Exe\lab2.exe'
$resultsDir = Join-Path $PSScriptRoot 'report-assets'
New-Item -ItemType Directory -Path $resultsDir -Force | Out-Null

# Personal Edition показывает стандартное уведомление перед запуском EXE.
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class Lab2Notice {
    private delegate bool Callback(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] private static extern bool EnumWindows(Callback callback, IntPtr p);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] private static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] private static extern IntPtr GetDlgItem(IntPtr h, int id);
    public static void Close(int processId) {
        EnumWindows(delegate(IntPtr h, IntPtr p) {
            uint owner; GetWindowThreadProcessId(h, out owner);
            if (owner == processId) {
                var title = new StringBuilder(256); GetWindowText(h, title, 256);
                if (title.ToString() == "Attention!") {
                    PostMessage(GetDlgItem(h, 1), 0x00F5, IntPtr.Zero, IntPtr.Zero);
                    PostMessage(h, 0x0010, IntPtr.Zero, IntPtr.Zero);
                }
            }
            return true;
        }, IntPtr.Zero);
    }
}
'@

function Check-Case([string]$Name, [int[]]$Yes, [int[]]$Expected, [string]$Prefix = '') {
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $exePath
    $info.WorkingDirectory = $PSScriptRoot
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = New-Object System.Text.UTF8Encoding($false)
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $info
    [void]$process.Start()
    $outTask = $process.StandardOutput.ReadToEndAsync()
    $errTask = $process.StandardError.ReadToEndAsync()
    $inputText = $Prefix
    foreach ($id in 1..19) {
        if ($Yes -contains $id) { $inputText += "1`n" } else { $inputText += "0`n" }
    }
    $process.StandardInput.Write($inputText + "`n")
    $process.StandardInput.Close()
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    while (-not $process.WaitForExit(100) -and [DateTime]::UtcNow -lt $deadline) { [Lab2Notice]::Close($process.Id) }
    if (-not $process.HasExited) {
        $process.Kill()
        $process.WaitForExit()
        throw ($Name + ': timeout' + "`n" + $outTask.Result + "`n" + $errTask.Result)
    }
    $output = $outTask.Result
    $errors = $errTask.Result
    if ($process.ExitCode -ne 0) { throw ($Name + ': exit ' + $process.ExitCode + ' ' + $errors + ' ' + $output) }
    $actual = @([regex]::Matches($output, '(?m)^F(\d+):') | ForEach-Object { [int]$_.Groups[1].Value })
    if (($actual -join ',') -ne ($Expected -join ',')) { throw ($Name + ': expected ' + ($Expected -join ',') + ', got ' + ($actual -join ',') + "`n" + $output) }
    $questions = @([regex]::Matches($output, 'F(\d+)\. [^\r\n]*? \[1/0\]:'))
    if (($questions | ForEach-Object { $_.Groups[1].Value }) -join ',' -ne ((1..19) -join ',')) { throw ($Name + ': wrong question order') }
    if ($Prefix -ne '' -and [regex]::Matches($output, 'Введите 1 или 0:').Count -ne 3) { throw 'Input validation failed' }
    $header = 'Положительные ответы: ' + $(if ($Yes.Count) { ($Yes | ForEach-Object { 'F' + $_ }) -join ', ' } else { 'нет' })
    [System.IO.File]::WriteAllText((Join-Path $resultsDir ($Name + '.txt')), $header + "`r`n`r`n" + $output, (New-Object System.Text.UTF8Encoding($true)))
    $process.Dispose()
    Write-Host ('PASS ' + $Name)
}

Check-Case 'all-no' @() @()
Check-Case 'all-yes' (1..19) (20..26)
Check-Case 'only-f1' @(1) @(26)
Check-Case 'only-f4' @(4) @(20,26)
Check-Case 'only-f18' @(18) @(25,26)
Check-Case 'invalid-input' @() @() "x`n2`n`n"
Write-Host 'All 6 checks passed.'
