# cuts.ps1 <script> : cut the script after each top-level and nested statement end, run each cut through iex in a child pwsh, report the cuts that ran install code.
param([string] $Script, [string] $Pwsh = 'pwsh')
$text = Get-Content -Raw -LiteralPath $Script
$tokens = $null; $errs = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$errs)
$ends = $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.StatementAst] }, $true) | ForEach-Object { $_.Extent.EndOffset } | Sort-Object -Unique
$work = Join-Path $PWD 'cutwork'; New-Item -ItemType Directory -Force $work | Out-Null
$n = 0; $ran = 0; $made = 0
foreach ($e in $ends) {
    $n++
    $cut = $text.Substring(0, $e)
    $d = Join-Path $work "c$n"; New-Item -ItemType Directory -Force $d | Out-Null
    Set-Content -LiteralPath "$d/cut.ps1" -Value $cut -NoNewline
    $env:LOCALAPPDATA = "$d/local"; $env:TALON_DOWNLOAD_BASE = 'http://127.0.0.1:9'; $env:TALON_YES = '1'; $env:CI = 'true'; $env:PROCESSOR_ARCHITECTURE = 'AMD64'
    $o = & $Pwsh -NoProfile -Command "iex (Get-Content -Raw '$d/cut.ps1')" 2>&1 | Out-String
    $line = ($cut -split "`n").Count
    $r = $o -match 'This installs|downloading'
    $m = Test-Path "$d/local"
    if ($r) { $ran++ }; if ($m) { $made++ }
    if ($r -or $m) { "cut at offset $e (line $line): ran install code={0}, dir made={1}" -f $r, $m }
}
"{0}: {1} cuts, {2} ran install output, {3} made the bin dir" -f $Script, $n, $ran, $made
Remove-Item -Recurse -Force $work
