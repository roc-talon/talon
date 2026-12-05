# Tests for install.ps1 (slice 276, Design Q656). Plain PowerShell asserts, no Pester. Output as install/test.sh: "ok   text", "FAIL text".
# Rules: R-IS14 (new: a cut install.ps1 runs nothing), R-IS11 R-IS12 R-IS13 (also for install.ps1), R-IS1 (also PowerShell 7), R-S7 (CI runs this file),
#        R-S3 R-S4 R-EV10 R-NI15 (removed by Design Q694, slice 293) R-IS2 R-IS3 R-IS4 R-IS5 R-IS6 R-IS7 (DESIGN-CLI.md 6.5), R-IS6 read check (slice 287, Q681, Q687; not run by its test agent: no PowerShell), R-IS5 progress bar (slice 294, Q699, Q700; not run by its test agent: no PowerShell).
# Usage: powershell -NoProfile -File install/test.ps1            all cases (Windows PowerShell 5.1 or PowerShell 7 on Windows)
#        pwsh -NoProfile -File install/test.ps1 -Only Parse      the cases that need no Windows (Linux, macOS, Windows)
# The release is fake and local: a Python HTTP server on 127.0.0.1 (not file://: pwsh 7 does not read it). The fake tln.exe is built with csc.exe (.NET Framework 4).
# No test uses the network. Temp files go in RUNNER_TEMP or <repo>/.tmp, never /tmp. Each child process has a time limit.
# Output texts that the design does not give (TW24, proposals for the review): "skip" in the output of a skipped download (R-IS12), "another tln" in the note (R-IS13).
param([ValidateSet('All', 'Parse')] [string] $Only = 'All')

$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Install = Join-Path $Here 'install.ps1'
$RepoRoot = Split-Path -Parent $Here
$IsWin = ($PSVersionTable.PSVersion.Major -lt 6) -or [bool]$IsWindows
$ShellPath = (Get-Process -Id $PID).Path
$Sep = [IO.Path]::PathSeparator
$script:pass = 0; $script:fail = 0

function Ok([string] $Text) { $script:pass++; Write-Output "ok   $Text" }
function Bad([string] $Text, [string] $Detail = '') {
    $script:fail++; Write-Output "FAIL $Text"
    if ($Detail) { ($Detail -split "`r?`n" | Select-Object -First 25 | ForEach-Object { "     | $_" }) -join "`n" | Write-Output }
}
function Assert-That([bool] $Cond, [string] $Text, [string] $Detail = '') { if ($Cond) { Ok $Text } else { Bad $Text $Detail } }
function Skip([string] $Text, [string] $Why) { Write-Host "skip $Text ($Why)" }
# Does a case run? $win: the case needs a real tln.exe (Windows only, not in -Only Parse).
function Want([string] $Text, [bool] $win) {
    if ($win -and -not $IsWin) { Skip $Text 'Windows only'; return $false }
    if ($win -and $Only -eq 'Parse') { Skip $Text 'not in -Only Parse'; return $false }
    return $true
}

# R-IS5 (slice 294, Design Q699, Q700; not run by its test agent: no PowerShell): the download of tln shows the progress bar of Invoke-WebRequest on PowerShell 7 and later only;
# on Windows PowerShell 5.1 it stays off (the bar makes the download slow there). The download of sha256sums.txt may stay silent.
# A behavior check of the setting, so it runs in -Only Parse too: the lines of install.ps1 that set the setting, from `$oldProgress` up to the download of the asset, run with a given major version,
# and the value of `$ProgressPreference` at the download must be: 7 -> not SilentlyContinue, 5 -> SilentlyContinue.
if (Want 'R-IS5 the tln download shows the progress bar on PowerShell 7 and later' $false) {
    $insText = [IO.File]::ReadAllText($Install)
    $at = $insText.IndexOf('Invoke-WebRequest -Uri "$Url/$Asset"')
    $from = $insText.IndexOf('$oldProgress = $ProgressPreference')
    if ($at -lt 0 -or $from -lt 0 -or $from -gt $at) { Bad 'R-IS5 progress bar: the download of the asset or $oldProgress not found in install.ps1' }
    else {
        # The lines from $oldProgress to the line before the download that set or test the setting, each a one-line statement (for example
        # `if ($PSVersionTable.PSVersion.Major -ge 6) { $ProgressPreference = $oldProgress }`). `$PSVersionTable.PSVersion.Major` is replaced by the version under test.
        $body = ($insText.Substring($from, $at - $from) -split "`r?`n") | Where-Object { $_ -match 'ProgressPreference' }
        $probe = { param([int] $major, [string[]] $lines)
            $ProgressPreference = 'Continue'
            $code = ($lines -join "`n").Replace('$PSVersionTable.PSVersion.Major', [string]$major)
            try { . ([scriptblock]::Create($code)) } catch { return "error: $($_.Exception.Message)" }
            return [string]$ProgressPreference
        }
        $p7 = & $probe 7 $body
        $p5 = & $probe 5 $body
        Assert-That ($p7 -ne 'SilentlyContinue' -and $p7 -notlike 'error:*' -and $p5 -eq 'SilentlyContinue') 'R-IS5 the tln download shows the progress bar on PowerShell 7+, not on 5.1' "PowerShell 7: $p7; 5.1: $p5"
    }
}

# Root of the work files: RUNNER_TEMP on CI, else <repo>/.tmp
$Base0 = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { Join-Path $RepoRoot '.tmp' }
$Root = Join-Path $Base0 ("install-test-{0}" -f $PID)
New-Item -ItemType Directory -Force -Path $Root | Out-Null
$script:caseN = 0
function New-Case { $script:caseN++; $d = Join-Path $Root ("case{0}" -f $script:caseN); New-Item -ItemType Directory -Force -Path $d | Out-Null; return $d }

# ---------------------------------------------------------------- child processes (each with a time limit)
function Quote-Arg([string] $a) { if ($a -ne '' -and $a -notmatch '[\s"]') { return $a }; return '"' + ($a -replace '"', '\"') + '"' }
function Invoke-Child {
    param([string] $File, [string[]] $ChildArgs, [hashtable] $EnvVars = @{}, [int] $TimeoutSec = 120)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $File
    $psi.Arguments = ($ChildArgs | ForEach-Object { Quote-Arg $_ }) -join ' '
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardInput = $true
    foreach ($k in $EnvVars.Keys) {
        if ($null -eq $EnvVars[$k]) { if ($psi.EnvironmentVariables.ContainsKey($k)) { $psi.EnvironmentVariables.Remove($k) } }
        else { $psi.EnvironmentVariables[$k] = [string]$EnvVars[$k] }
    }
    $p = [System.Diagnostics.Process]::Start($psi)
    $p.StandardInput.Close()
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    $timedOut = $false
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { $timedOut = $true; try { $p.Kill() } catch { } }
    $p.WaitForExit()
    return [pscustomobject]@{ Exit = $(if ($timedOut) { -1 } else { $p.ExitCode }); Out = ($so.Result + $se.Result); TimedOut = $timedOut }
}
function Encode([string] $s) { return [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($s)) }
function Pwsh-Args { $a = @('-NoProfile', '-NonInteractive', '-OutputFormat', 'Text'); if ($IsWin) { $a += @('-ExecutionPolicy', 'Bypass') }; return $a }

# The environment of the fake machine (R-IS2: AMD64; R-NI15: CI=true; no gh login; no TALON_ variables of the user)
function New-Env([string] $Work, [string] $DownloadBase, [hashtable] $Extra = @{}) {
    $e = @{
        LOCALAPPDATA = (Join-Path $Work 'local'); HOME = (Join-Path $Work 'home'); USERPROFILE = (Join-Path $Work 'home'); TMPDIR = $Work
        PROCESSOR_ARCHITECTURE = 'AMD64'; PROCESSOR_ARCHITEW6432 = $null; CI = 'true'; NO_COLOR = '1'
        TALON_DOWNLOAD_BASE = $DownloadBase; TALON_VERSION = $null; TALON_YES = $null; TALON_NO_MODIFY_PATH = $null; TALON_INTERACTIVE = $null; TALON_REPO = $null
        GH_TOKEN = $null; GITHUB_TOKEN = $null; GH_CONFIG_DIR = (Join-Path $Work 'gh'); NONINTERACTIVE = $null; DEBIAN_FRONTEND = $null
    }
    foreach ($k in $Extra.Keys) { $e[$k] = $Extra[$k] }
    return $e
}
function Bin-Of([string] $Work) { return (Join-Path (Join-Path (Join-Path $Work 'local') 'talon') 'bin') }
# Run install.ps1 as a file (exit codes are real)
function Run-File([hashtable] $EnvVars, [string[]] $ScriptArgs = @()) {
    return Invoke-Child $ShellPath ((Pwsh-Args) + @('-File', $Install) + $ScriptArgs) $EnvVars
}
# Run install.ps1 as `irm | iex` does: the text is a string for iex, no file, no $PSCommandPath. Prints CAUGHT, AFTER and the value of $ErrorActionPreference after it.
function Run-Iex([hashtable] $EnvVars) {
    $cmd = "try { iex (Get-Content -Raw -LiteralPath '$Install') } catch { Write-Output ('CAUGHT: ' + `$_.Exception.Message) }; Write-Output 'AFTER'; Write-Output ('EAP=' + `$ErrorActionPreference)"
    return Invoke-Child $ShellPath ((Pwsh-Args) + @('-EncodedCommand', (Encode $cmd))) $EnvVars
}
# Run install.ps1 as & ([scriptblock]::Create((irm ...))) -Version ... (R-S4)
function Run-Block([hashtable] $EnvVars, [string] $BlockArgs) {
    $cmd = "try { & ([scriptblock]::Create((Get-Content -Raw -LiteralPath '$Install'))) $BlockArgs } catch { Write-Output ('CAUGHT: ' + `$_.Exception.Message) }; Write-Output 'AFTER'"
    return Invoke-Child $ShellPath ((Pwsh-Args) + @('-EncodedCommand', (Encode $cmd))) $EnvVars
}

# ---------------------------------------------------------------- the fake release and the HTTP server
function Get-Sha([string] $Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Add-Release([string] $Dir, [string] $ExeSource, [string] $SumsMode = 'ok') {
    New-Item -ItemType Directory -Force -Path $Dir | Out-Null
    Copy-Item -LiteralPath $ExeSource -Destination (Join-Path $Dir 'tln-x64win.exe')
    $sha = Get-Sha $ExeSource
    $line = switch ($SumsMode) {
        'ok' { "$sha  tln-x64win.exe" }
        'mismatch' { ('0' * 64) + '  tln-x64win.exe' }
        'noline' { "$sha  tln-x64musl" }
    }
    [IO.File]::WriteAllText((Join-Path $Dir 'sha256sums.txt'), $line + "`n")
}

$ServerPy = @'
import http.server, sys
root, port, log, cutfile = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=root, **k)
    def log_message(self, *a): pass
    def log_request(self, code='-', size='-'):
        with open(log, 'a') as f: f.write('%s %s %s\n' % (self.command, self.path, code))
    def do_GET(self):
        if not self.path.startswith('/cut/'): return super().do_GET()
        body = open(cutfile, 'rb').read(); mode = self.path[5:]
        self.send_response(200); self.send_header('Content-Type', 'text/plain; charset=utf-8')
        if mode == 'cl':  # Content-Length larger than the data sent
            self.send_header('Content-Length', str(len(body) + 50)); self.end_headers(); self.wfile.write(body)
        elif mode == 'chunk':  # chunked, no end chunk
            self.send_header('Transfer-Encoding', 'chunked'); self.end_headers(); self.wfile.write(b'%x\r\n' % len(body) + body + b'\r\n')
        else:  # no length, no chunked: the body ends when the connection closes
            self.send_header('Connection', 'close'); self.end_headers(); self.wfile.write(body)
        self.wfile.flush(); self.close_connection = True
http.server.ThreadingHTTPServer(('127.0.0.1', port), H).serve_forever()
'@

function Find-Python {
    foreach ($n in 'python3', 'python') {
        $c = Get-Command $n -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { $r = Invoke-Child $c.Source @('-c', 'print(40+2)') @{} 20; if ($r.Out.Trim() -eq '42') { return $c.Source } }
    }
    return $null
}

# ---------------------------------------------------------------- setup of the shared work
$Web = Join-Path $Root 'web'; $ServerLog = Join-Path $Root 'server.log'; $CutFile = Join-Path $Root 'cut.txt'
$script:Server = $null
function Log-Count([string] $Pattern) { return @(Get-Content -LiteralPath $ServerLog -ErrorAction SilentlyContinue | Where-Object { $_ -like $Pattern }).Count }
function Temp-Files([string] $Bin) { return @(Get-ChildItem -LiteralPath $Bin -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '.tln.*' -or $_.Name -like '.sums.*' -or $_.Name -like 'tln.*.del' }).Count }

try {
    $py = Find-Python
    if (-not $py) { Bad 'python3 or python is needed for the fake release server'; throw 'no python' }
    $Port = & {
        $l = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $l.Start(); $p = $l.LocalEndpoint.Port; $l.Stop(); return $p
    }
    $BaseUrl = "http://127.0.0.1:$Port/rel"
    $DeadBase = 'http://127.0.0.1:9'

    # The exes: on Windows real ones built with csc.exe (R-IS5 and R-S3 need an exe that starts, or does not). Elsewhere plain bytes (no case runs them).
    $ExeSrc = @'
using System; using System.IO; using System.Reflection;
class Tln {
    static int Main(string[] a) {
        string self = Assembly.GetExecutingAssembly().Location;
        string dir = Path.GetDirectoryName(self);
#if V040
        const string Ver = "0.4.0";
#elif V031
        const string Ver = "0.3.1";
#elif CHK19
        const string Ver = "0.3.4";
#elif CHK2
        const string Ver = "0.0.4";
#else
        const string Ver = "bad";
#endif
        if (a.Length > 0 && a[0] == "--version") {
#if BAD
            return 3;
#else
            File.AppendAllText(Path.Combine(dir, "version.log"), self + "\n");
            Console.WriteLine("tln " + Ver);
            return 0;
#endif
        }
        // R-IS6 (slice 287, Q687): each call other than --version is logged as <file>|<arguments>. `setup --check`: CHK19 says that tools.json is newer (exit 19, the R-TF3 text),
        // CHK2 is a tln before 0.0.3 (exit 2, the R-FL12 text), the others find the files readable (exit 0). The check writes no setup.log.
        File.AppendAllText(Path.Combine(dir, "calls.log"), self + "|" + string.Join(" ", a) + "\n");
        if (a.Length == 2 && a[0] == "setup" && a[1] == "--check") {
#if CHK19
            string f = Path.Combine(Path.Combine(Environment.GetEnvironmentVariable("LOCALAPPDATA"), "talon"), "tools.json");
            Console.Error.WriteLine("tln: error: " + f + ": format 2 is newer than this tln (format 1). Update tln (tln tool update talon), or move " + f + " away to start fresh");
            return 19;
#elif CHK2
            Console.Error.WriteLine("tln: error: flag '--check' is not for 'setup'");
            return 2;
#else
            return 0;
#endif
        }
        File.WriteAllText(Path.Combine(dir, "setup.log"), string.Join(" ", a) + "\n");
        return 0;
    }
}
'@
    $Exes = Join-Path $Root 'exes'; New-Item -ItemType Directory -Force -Path $Exes | Out-Null
    $Exe040 = Join-Path $Exes 'tln040.exe'; $Exe031 = Join-Path $Exes 'tln031.exe'; $ExeBad = Join-Path $Exes 'tlnbad.exe'; $ExeChk19 = Join-Path $Exes 'tlnchk19.exe'; $ExeChk2 = Join-Path $Exes 'tlnchk2.exe'; $ExeFake = Join-Path $Exes 'fake.exe'
    [IO.File]::WriteAllText($ExeFake, "not an exe, fake bytes`n")
    if ($IsWin -and $Only -ne 'Parse') {
        $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
        if (-not (Test-Path -LiteralPath $csc)) { Bad "csc.exe not found at $csc"; throw 'no csc' }
        $src = Join-Path $Exes 'tln.cs'; [IO.File]::WriteAllText($src, $ExeSrc)
        foreach ($b in @(@($Exe040, 'V040'), @($Exe031, 'V031'), @($ExeBad, 'BAD'), @($ExeChk19, 'CHK19'), @($ExeChk2, 'CHK2'))) {
            $r = Invoke-Child $csc @('/nologo', '/target:exe', "/define:$($b[1])", "/out:$($b[0])", $src) @{} 120
            if ($r.Exit -ne 0) { Bad "csc.exe failed for $($b[1])" $r.Out; throw 'csc failed' }
        }
    }
    else { foreach ($x in $Exe040, $Exe031, $ExeBad, $ExeChk19, $ExeChk2) { Copy-Item -LiteralPath $ExeFake -Destination $x } }

    Add-Release (Join-Path $Web 'rel/latest/download') $Exe040
    Add-Release (Join-Path $Web 'rel/download/v0.3.1') $Exe031
    Add-Release (Join-Path $Web 'rel/download/v0.0.1') $ExeFake 'noline'
    Add-Release (Join-Path $Web 'rel/download/v0.0.2') $ExeFake 'mismatch'
    Add-Release (Join-Path $Web 'rel/download/v0.0.3') $ExeBad
    Add-Release (Join-Path $Web 'rel/download/v0.3.4') $ExeChk19
    Add-Release (Join-Path $Web 'rel/download/v0.0.4') $ExeChk2
    [IO.File]::WriteAllText($ServerLog, '')

    # the cut body for the irm cases (F): the script without its last line
    $scriptText = [IO.File]::ReadAllText($Install)
    $trim = $scriptText.TrimEnd()
    [IO.File]::WriteAllText($CutFile, $trim.Substring(0, $trim.LastIndexOf("`n") + 1))
    $srvPy = Join-Path $Root 'server.py'; [IO.File]::WriteAllText($srvPy, $ServerPy)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $py; $psi.Arguments = (@('-u', '-I', $srvPy, $Web, "$Port", $ServerLog, $CutFile) | ForEach-Object { Quote-Arg $_ }) -join ' '
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $script:Server = [System.Diagnostics.Process]::Start($psi)
    $up = $false
    for ($i = 0; $i -lt 100 -and -not $up; $i++) {
        try { $c = New-Object System.Net.Sockets.TcpClient; $c.Connect('127.0.0.1', $Port); $c.Close(); $up = $true } catch { Start-Sleep -Milliseconds 100 }
    }
    if (-not $up) { Bad 'the fake release server did not start'; throw 'no server' }

    # ================================================================ guard shape and truncation (R-IS14)
    $tokens = $null; $errs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($scriptText, [ref]$tokens, [ref]$errs)
    Assert-That ($errs.Count -eq 0) 'R-IS14 install.ps1 parses with no error' (($errs | ForEach-Object { $_.Message }) -join "`n")

    # R-IS14: the guard is in the shipped file. One function, then one call with no argument as the LAST statement.
    $top = @($ast.EndBlock.Statements)
    $calls = @($top | Where-Object { $_ -isnot [System.Management.Automation.Language.FunctionDefinitionAst] })
    $isGuard = $false
    if ($top.Count -eq 2 -and $top[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $top[0].Name -eq 'Install-Talon' -and $calls.Count -eq 1) {
        $last = $top[1]
        if ($last -is [System.Management.Automation.Language.PipelineAst] -and $last.PipelineElements.Count -eq 1 -and $last.PipelineElements[0] -is [System.Management.Automation.Language.CommandAst]) {
            $ce = $last.PipelineElements[0].CommandElements
            $isGuard = ($ce.Count -eq 1 -and $ce[0].Value -eq 'Install-Talon')
        }
    }
    Assert-That $isGuard 'R-IS14 guard: the top level is function Install-Talon and a last call `Install-Talon` with no argument, and nothing else' ("top-level statements: " + (($top | ForEach-Object { $_.GetType().Name }) -join ', '))
    $lastLine = ($trim -split "`r?`n" | Select-Object -Last 1).Trim()
    Assert-That ($lastLine -eq 'Install-Talon') 'R-IS14 guard: the last line of the file is `Install-Talon`' "last line: $lastLine"
    Assert-That ($null -ne $ast.ParamBlock -and $ast.ParamBlock.Extent.StartOffset -lt $top[0].Extent.StartOffset) 'R-IS14 R-S4 param() stays before the function (the -Version form works)'

    # R-IS14: the truncation sweep. One child shell for all cuts: each cut runs through iex in its own scope, with its own LOCALAPPDATA.
    $Harness = @'
$ErrorActionPreference = 'Continue'
$text = [IO.File]::ReadAllText($env:TT_SCRIPT)
$tokens = $null; $errs = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$errs)
$offs = @{}
foreach ($s in $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.StatementAst] }, $true)) { $offs[[int]$s.Extent.EndOffset] = 's' }
# every character of the last 3 lines (inside the call name, inside the last statements) and every 64th character (inside strings and words)
$lines = $text.TrimEnd() -split "`n"
$tailStart = $text.Length - (($lines | Select-Object -Last 3) -join "`n").Length - 2
if ($tailStart -lt 0) { $tailStart = 0 }
for ($o = $tailStart; $o -le $text.Length; $o++) { if (-not $offs.ContainsKey($o)) { $offs[$o] = 'c' } }
for ($o = 1; $o -le $text.Length; $o += 64) { if (-not $offs.ContainsKey($o)) { $offs[$o] = 'b' } }
$offs[[int]$text.Length] = 'f'
foreach ($o in ($offs.Keys | Sort-Object)) {
    $cut = $text.Substring(0, $o)
    $full = ($cut.TrimEnd() -eq $text.TrimEnd())
    $d = Join-Path $env:TT_WORK "c$o"; New-Item -ItemType Directory -Force -Path $d | Out-Null
    $env:LOCALAPPDATA = Join-Path $d 'local'; $env:HOME = Join-Path $d 'home'; $env:USERPROFILE = $env:HOME
    $env:TALON_DOWNLOAD_BASE = $env:TT_BASE; $env:TALON_YES = '1'; $env:CI = 'true'; $env:PROCESSOR_ARCHITECTURE = 'AMD64'
    # output is collected item by item: text printed before a throw is kept
    $sb = New-Object System.Text.StringBuilder
    & { param($c) try { iex $c *>&1 | ForEach-Object { [void]$sb.AppendLine("$_") } } catch { $null = $_ } } $cut # the text of a parse error quotes the code, so only the output before a throw is scanned
    $out = $sb.ToString()
    $ran = [bool]($out -match 'This installs|downloading|sha256 ok|installed ')
    $made = (Test-Path -LiteralPath (Join-Path $d 'local')) -or ($null -ne (Get-ChildItem -LiteralPath $d -Recurse -Force -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -in 'tln.exe', 'setup.log' } | Select-Object -First 1))
    "CUT|$o|$($offs[$o])|$full|$ran|$made"
}
'DONE'
'@
    function Run-Sweep([string] $Name, [string] $DownloadBase, [bool] $Live) {
        $work = New-Case
        $e = @{ TT_SCRIPT = $Install; TT_WORK = $work; TT_BASE = $DownloadBase; GH_TOKEN = $null; GITHUB_TOKEN = $null }
        $r = Invoke-Child $ShellPath ((Pwsh-Args) + @('-EncodedCommand', (Encode $Harness))) $e 600
        $rows = @($r.Out -split "`r?`n" | Where-Object { $_ -like 'CUT|*' } | ForEach-Object { $f = $_ -split '\|'; [pscustomobject]@{ Off = [int]$f[1]; Kind = $f[2]; Full = ($f[3] -eq 'True'); Ran = ($f[4] -eq 'True'); Made = ($f[5] -eq 'True') } })
        Assert-That ($r.Out -match '(?m)^DONE\s*$' -and -not $r.TimedOut) "R-IS14 sweep ($Name): the child shell ran all cuts and ended" ($r.Out.Substring([Math]::Max(0, $r.Out.Length - 800)))
        Assert-That ($rows.Count -ge 50) "R-IS14 sweep ($Name): at least 50 cuts ($($rows.Count) cuts: statement ends, the last 3 lines char by char, every 64th char)"
        $viol = @($rows | Where-Object { -not $_.Full -and ($_.Ran -or $_.Made) })
        Assert-That ($viol.Count -eq 0) "R-IS14 sweep ($Name): no cut runs install code or makes a file ($($viol.Count) of $(@($rows | Where-Object { -not $_.Full }).Count) cuts do)" (($viol | Select-Object -First 20 | ForEach-Object { "cut at offset $($_.Off) ($($_.Kind)): ran=$($_.Ran) made=$($_.Made)" }) -join "`n")
        $full = @($rows | Where-Object { $_.Full })
        Assert-That ($full.Count -ge 1 -and @($full | Where-Object { $_.Ran }).Count -eq $full.Count) "R-IS14 sweep ($Name): the complete script does start (the test can fail)"
    }
    Run-Sweep 'dead download base' $DeadBase $false
    if (Want 'R-IS14 sweep (live fake release): no cut makes tln.exe or runs setup' $true) { Run-Sweep 'live fake release' $BaseUrl $true }

    # R-IS14, slice F: a body cut by the server. irm may return it with no error (close-delimited body), then `| iex` must run nothing. The facts are printed.
    $irmCmd = @'
foreach ($m in 'cl', 'chunk', 'close') {
    try {
        $b = [string](Invoke-RestMethod -Uri "$($env:TT_URL)/cut/$m" -UseBasicParsing)
        $sb = New-Object System.Text.StringBuilder
        & { param($c) try { iex $c *>&1 | ForEach-Object { [void]$sb.AppendLine("$_") } } catch { $null = $_ } } $b
        "IRM $m GOT $($b.Length) RAN $([bool]($sb.ToString() -match 'This installs|downloading'))"
    }
    catch { "IRM $m ERR $($_.Exception.Message)" }
}
'@
    $work = New-Case
    $r = Invoke-Child $ShellPath ((Pwsh-Args) + @('-EncodedCommand', (Encode $irmCmd))) (New-Env $work $DeadBase @{ TT_URL = "http://127.0.0.1:$Port"; TALON_YES = '1' }) 120
    foreach ($m in 'cl', 'chunk', 'close') {
        $line = @($r.Out -split "`r?`n" | Where-Object { $_ -like "IRM $m *" }) | Select-Object -First 1
        Assert-That ([bool]$line) "R-IS14 irm of a cut body ($m): the child answered (PowerShell $($PSVersionTable.PSVersion))" $r.Out
        if ($line) {
            Write-Output "note $line"
            Assert-That ($line -notmatch 'RAN True') "R-IS14 irm of a cut body ($m) then iex: nothing runs" $line
        }
    }

    # ================================================================ errors and texts (no real exe needed)
    # R-S4 R-EV10: -Version and TALON_VERSION choose the release URL; R-IS7: a missing release is exit 15
    $work = New-Case
    $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', 'v9.9.9')
    Assert-That ($r.Exit -eq 15 -and $r.Out -match 'download/v9\.9\.9/' -and $r.Out -match 'Talon 9\.9\.9') 'R-IS7 R-S4 -Version v9.9.9, no such release: exit 15, the URL has v9.9.9' "exit $($r.Exit)`n$($r.Out)"
    $r = Run-Iex (New-Env $work $BaseUrl @{ TALON_YES = '1'; TALON_VERSION = '9.9.9' })
    Assert-That ($r.Out -match 'CAUGHT: install\.ps1: error: download failed' -and $r.Out -match 'download/v9\.9\.9/') 'R-EV10 R-IS7 iex form, TALON_VERSION=9.9.9: the error is thrown and can be caught' $r.Out
    Assert-That ($r.Out -match '(?m)^AFTER' -and $r.Out -match '(?m)^EAP=Continue\s*$') 'R-IS14 R-IS7 after iex the shell goes on and its $ErrorActionPreference is as before (the settings are inside the function)' $r.Out
    $r = Run-Block (New-Env $work $BaseUrl @{ TALON_YES = '1' }) '-Version 9.9.9'
    Assert-That ($r.Out -match 'download/v9\.9\.9/' -and $r.Out -match 'CAUGHT: install\.ps1: error: download failed') 'R-S4 & ([scriptblock]::Create(...)) -Version 9.9.9 works (param() is first)' $r.Out

    # R-IS3: no line for the asset in sha256sums.txt: exit 16
    $work = New-Case
    $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.0.1')
    Assert-That ($r.Exit -eq 16 -and $r.Out -match 'no line for tln-x64win\.exe') 'R-IS3 sha256sums.txt has no line for the asset: exit 16' "exit $($r.Exit)`n$($r.Out)"
    Assert-That ((Temp-Files (Bin-Of $work)) -eq 0 -and -not (Test-Path -LiteralPath (Join-Path (Bin-Of $work) 'tln.exe'))) 'R-IS3 R-IS5 no tln.exe and no temp file after it'

    # R-IS3 R-IS7 R-IS5: sha256 mismatch: exit 16, the old tln.exe is kept, no temp file
    $work = New-Case
    $bin = Bin-Of $work; New-Item -ItemType Directory -Force -Path $bin | Out-Null
    [IO.File]::WriteAllText((Join-Path $bin 'tln.exe'), 'old')
    $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.0.2')
    Assert-That ($r.Exit -eq 16 -and $r.Out -match 'sha256 mismatch') 'R-IS3 R-IS7 sha256 mismatch: exit 16' "exit $($r.Exit)`n$($r.Out)"
    Assert-That ([IO.File]::ReadAllText((Join-Path $bin 'tln.exe')) -eq 'old' -and (Temp-Files $bin) -eq 0 -and -not (Test-Path -LiteralPath (Join-Path $bin 'setup.log'))) 'R-IS5 R-IS3 sha256 mismatch: the old tln.exe is kept, no temp file, setup did not run'

    # R-IS4 (slice 293, Design Q694 D3: R-NI15 is removed; NOT RUN by its test agent: no PowerShell): the script asks no question in any mode, so it prints no "Non-interactive mode" line (a proposal, TW24).
    # With TALON_YES (or -Yes): no prompt and no such text, as before.
    $work = New-Case
    $r = Run-File (New-Env $work $DeadBase) @()
    Assert-That ($r.Out -notmatch 'Non-interactive mode' -and $r.Out -notmatch 'Proceed\?') 'R-IS4 (slice 293) CI=true: no "Non-interactive mode" line, no "Proceed?"' $r.Out
    # R-ST20 (slice 291, Design Q692 D9, Q693; not run by its test agent: no PowerShell): user output names no section of the design files (the banner said "DESIGN-CLI.md 6.7").
    Assert-That ($r.Out -notmatch 'DESIGN') 'R-ST20 the output names no design file' $r.Out
    $r = Run-File (New-Env $work $DeadBase @{ TALON_YES = '1' }) @()
    Assert-That ($r.Out -notmatch 'Proceed\?' -and $r.Out -notmatch 'Non-interactive') 'R-NI15 R-EV10 TALON_YES=1: no prompt and no non-interactive text' $r.Out
    $r = Run-File (New-Env $work $DeadBase) @('-Yes')
    Assert-That ($r.Out -notmatch 'Proceed\?' -and $r.Out -notmatch 'Non-interactive') 'R-NI15 -Yes: no prompt and no non-interactive text' $r.Out

    # R-IS2: arch
    $r = Run-File (New-Env $work $DeadBase @{ TALON_YES = '1'; PROCESSOR_ARCHITECTURE = 'ARM64' }) @()
    Assert-That ($r.Out -match 'no native Windows ARM64 build' -and $r.Out -match 'tln-x64win\.exe') 'R-IS2 ARM64: a note, and the x64 build is chosen' $r.Out
    $r = Run-File (New-Env $work $DeadBase @{ TALON_YES = '1'; PROCESSOR_ARCHITECTURE = 'x86' }) @()
    Assert-That ($r.Exit -eq 1 -and $r.Out -match 'no prebuilt tln for Windows on x86') 'R-IS2 x86: exit 1 and the error text' "exit $($r.Exit)`n$($r.Out)"

    # ================================================================ real tln.exe (Windows only)
    function Setup-Log([string] $Bin) { $p = Join-Path $Bin 'setup.log'; if (Test-Path -LiteralPath $p) { return (Get-Content -LiteralPath $p -Raw).Trim() } else { return $null } }
    function Version-Of([string] $Exe) { return (& $Exe --version 2>$null) }

    if (Want 'R-IS1 R-IS5 R-IS6 install the newest release' $true) {
        $work = New-Case; $bin = Bin-Of $work
        $r = Run-File (New-Env $work $BaseUrl) @('-NoModifyPath')
        Assert-That ($r.Exit -eq 0 -and $r.Out -match 'tln 0\.4\.0') 'R-IS1 install the newest: exit 0, says tln 0.4.0' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ((Test-Path -LiteralPath "$bin\tln.exe") -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe040)) 'R-IS1 tln.exe in the bin dir is the 0.4.0 exe'
        Assert-That ((Setup-Log $bin) -eq 'setup --no-modify-path') 'R-IS6 setup gets --no-modify-path' "setup.log: $(Setup-Log $bin)"
        Assert-That ((Temp-Files $bin) -eq 0) 'R-IS5 no temp file in the bin dir'
        Assert-That ($r.Out -notmatch 'Non-interactive mode' -and $r.Out -notmatch 'Proceed\?') 'R-IS4 (slice 293, not run: no PowerShell) the script asks nothing and prints no "Non-interactive mode" line'
    }

    if (Want 'R-S4 R-EV10 R-NI15 exact version, -Yes, TALON_VERSION, TALON_YES' $true) {
        $work = New-Case; $bin = Bin-Of $work
        $r = Run-File (New-Env $work $BaseUrl) @('-Version', 'v0.3.1', '-Yes')
        Assert-That ($r.Exit -eq 0 -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe031) -and (Setup-Log $bin) -eq 'setup --yes') 'R-S4 R-NI15 -Version v0.3.1 -Yes: 0.3.1 installed, setup --yes' "exit $($r.Exit)`n$($r.Out)"
        $work = New-Case; $bin = Bin-Of $work
        $r = Run-Iex (New-Env $work $BaseUrl @{ TALON_VERSION = '0.3.1'; TALON_YES = '1' })
        Assert-That ($r.Out -notmatch 'CAUGHT' -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe031) -and (Setup-Log $bin) -eq 'setup --yes') 'R-EV10 R-NI15 iex form, TALON_VERSION=0.3.1 TALON_YES=1: 0.3.1 installed, setup --yes' $r.Out
        $work = New-Case; $bin = Bin-Of $work
        $r = Run-Block (New-Env $work $BaseUrl) '-Version 0.3.1 -Yes'
        Assert-That ($r.Out -notmatch 'CAUGHT' -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe031) -and (Setup-Log $bin) -eq 'setup --yes') 'R-S4 the scriptblock form with -Version 0.3.1 -Yes: 0.3.1 installed' $r.Out
    }

    if (Want 'R-IS12 re-run, same release: no binary download, setup runs' $true) {
        $work = New-Case; $bin = Bin-Of $work; $env1 = New-Env $work $BaseUrl @{ TALON_YES = '1' }
        $null = Run-File $env1 @()
        Remove-Item -LiteralPath "$bin\setup.log" -Force
        $vl = @(Get-Content -LiteralPath "$bin\version.log").Count
        $exeGets = Log-Count 'GET /rel/latest/download/tln-x64win.exe *'; $sumGets = Log-Count 'GET /rel/latest/download/sha256sums.txt *'
        $r = Run-File $env1 @()
        Assert-That ($r.Exit -eq 0) 'R-IS12 re-run exits 0' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ((Log-Count 'GET /rel/latest/download/tln-x64win.exe *') -eq $exeGets) 'R-IS12 re-run, same sha256: the binary is not fetched again'
        Assert-That ((Log-Count 'GET /rel/latest/download/sha256sums.txt *') -eq $sumGets + 1) 'R-IS12 re-run: sha256sums.txt is fetched first'
        Assert-That ($r.Out -match '(?i)skip') 'R-IS12 re-run: the output says that the download is skipped' $r.Out
        $new = @(Get-Content -LiteralPath "$bin\version.log" | Select-Object -Skip $vl)
        Assert-That ($new.Count -ge 1 -and @($new | Where-Object { $_ -notlike '*\tln.exe' }).Count -eq 0) 'R-IS12 re-run: --version ran on the installed tln.exe only' ($new -join "`n")
        Assert-That ((Setup-Log $bin) -eq 'setup --yes' -and (Temp-Files $bin) -eq 0) 'R-IS12 R-IS6 re-run: setup runs, no temp file'
    }

    if (Want 'R-IS12 a damaged tln.exe is fetched again' $true) {
        $work = New-Case; $bin = Bin-Of $work; $env1 = New-Env $work $BaseUrl @{ TALON_YES = '1' }
        $null = Run-File $env1 @()
        [IO.File]::WriteAllText("$bin\tln.exe", 'damaged'); Remove-Item -LiteralPath "$bin\setup.log" -Force
        $exeGets = Log-Count 'GET /rel/latest/download/tln-x64win.exe *'
        $r = Run-File $env1 @()
        Assert-That ($r.Exit -eq 0 -and (Log-Count 'GET /rel/latest/download/tln-x64win.exe *') -eq $exeGets + 1 -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe040)) 'R-IS12 damaged tln.exe: fetched again and replaced' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ((Setup-Log $bin) -eq 'setup --yes') 'R-IS6 setup runs after the repair'
    }

    if (Want 'R-IS12 R-S3 the sha256 is equal but --version fails' $true) {
        $work = New-Case; $bin = Bin-Of $work; New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Copy-Item -LiteralPath $ExeBad -Destination "$bin\tln.exe"
        $exeGets = Log-Count 'GET /rel/download/v0.0.3/tln-x64win.exe *'
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.0.3')
        Assert-That ((Log-Count 'GET /rel/download/v0.0.3/tln-x64win.exe *') -eq $exeGets + 1) 'R-IS12 equal sha256 but --version fails: the binary is downloaded (tried)' $r.Out
        Assert-That ($r.Exit -eq 1 -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $ExeBad) -and (Temp-Files $bin) -eq 0 -and $null -eq (Setup-Log $bin)) 'R-S3 R-IS12 the new one does not start either: exit 1, old kept, no temp file, setup did not run' "exit $($r.Exit)`n$($r.Out)"
    }

    if (Want 'R-IS12 --version of another release: replaced' $true) {
        $work = New-Case; $bin = Bin-Of $work
        $null = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.3.1')
        Remove-Item -LiteralPath "$bin\setup.log" -Force
        $exeGets = Log-Count 'GET /rel/latest/download/tln-x64win.exe *'
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @()
        Assert-That ($r.Exit -eq 0 -and (Log-Count 'GET /rel/latest/download/tln-x64win.exe *') -eq $exeGets + 1 -and (Version-Of "$bin\tln.exe") -eq 'tln 0.4.0') 'R-IS12 installed 0.3.1, newest is 0.4.0: fetched and replaced' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ((Setup-Log $bin) -eq 'setup --yes') 'R-IS6 setup runs after the replace'
    }

    if (Want 'R-S3 R-IS5 a tln.exe that does not start keeps the old one' $true) {
        $work = New-Case; $bin = Bin-Of $work; New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Copy-Item -LiteralPath $Exe040 -Destination "$bin\tln.exe"
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.0.3')
        Assert-That ($r.Exit -eq 1 -and $r.Out -match 'does not start') 'R-S3 the new exe does not start: exit 1 and the text' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ((Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe040) -and (Temp-Files $bin) -eq 0 -and $null -eq (Setup-Log $bin)) 'R-S3 R-IS5 old tln.exe kept, no temp file, no setup'
    }

    if (Want 'R-IS13 note for another tln.exe on PATH, none for ours' $true) {
        $work = New-Case; $bin = Bin-Of $work
        $foreign = Join-Path $work 'foreign'; New-Item -ItemType Directory -Force -Path $foreign | Out-Null
        Copy-Item -LiteralPath $Exe031 -Destination "$foreign\tln.exe"
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1'; Path = "$foreign$Sep$env:PATH" }) @()
        Assert-That ($r.Exit -eq 0 -and $r.Out -match '(?i)note:.*another tln' -and $r.Out -match [regex]::Escape($foreign)) 'R-IS13 another tln.exe first on PATH: a note that names its folder' "exit $($r.Exit)`n$($r.Out)"
        $work = New-Case; $bin = Bin-Of $work
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1'; Path = "$bin$Sep$(Join-Path (Join-Path $work 'home') '.local\bin')$Sep$env:PATH" }) @()
        Assert-That ($r.Exit -eq 0 -and $r.Out -notmatch '(?i)another tln') 'R-IS13 tln.exe only in the bin dir (on PATH): no note' "exit $($r.Exit)`n$($r.Out)"
    }

    # R-IS6 (slice 287, Design Q681, Q687): the read check `tln setup --check` runs on the temp file after --version and before the R-ST10 rename of the old tln.exe. Only exit 19 stops the script.
    # NOT RUN by the test agent of slice 287 (no PowerShell on that machine): these cases run on the Windows CI jobs only. The exes do not read real data files: the define of each exe gives the answer.
    function Calls-Of([string] $Bin) { $p = Join-Path $Bin 'calls.log'; if (Test-Path -LiteralPath $p) { return @(Get-Content -LiteralPath $p) } else { return @() } }
    function Check-Calls([string] $Bin) { return @(Calls-Of $Bin | Where-Object { $_ -like '*|setup --check' }) }
    if (Want 'R-IS6 readable data files: setup --check on the temp file, then the rename and setup' $true) {
        $work = New-Case; $bin = Bin-Of $work; New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Copy-Item -LiteralPath $Exe040 -Destination "$bin\tln.exe"
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.3.1')
        $chk = @(Check-Calls $bin)  # @(): a function returns a 1-item array as a bare string, and then $chk[0] is its first char
        Assert-That ($r.Exit -eq 0 -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe031) -and (Setup-Log $bin) -eq 'setup --yes') 'R-IS6 readable data files: exit 0, 0.3.1 installed, setup --yes' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ($chk.Count -eq 1 -and $chk[0] -like '*\.tln.*|setup --check') 'R-IS6 setup --check ran once, on the temp file' ((Calls-Of $bin) -join "`n")
    }
    if (Want 'R-IS6 a newer data file: exit 19, the old tln.exe stays' $true) {
        $work = New-Case; $bin = Bin-Of $work; New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Copy-Item -LiteralPath $Exe040 -Destination "$bin\tln.exe"
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.3.4')
        $tf = Join-Path (Join-Path (Join-Path $work 'local') 'talon') 'tools.json'
        Assert-That ($r.Exit -eq 19) 'R-IS6 R-IS7 the check exits 19: install.ps1 exits 19' "exit $($r.Exit)`n$($r.Out)"
        Assert-That ((Get-Sha "$bin\tln.exe") -eq (Get-Sha $Exe040) -and (Temp-Files $bin) -eq 0 -and $null -eq (Setup-Log $bin)) 'R-IS6 R-ST10 the old tln.exe is kept (not renamed), no temp file, no setup' ((Calls-Of $bin) -join "`n")
        $iT = $r.Out.IndexOf("tln: error: $tf"); $i1 = $r.Out.IndexOf('tln 0.3.4 cannot read a data file that a newer tln wrote (the error above names it). The installed tln is kept.'); $i2 = $r.Out.IndexOf('To use tln 0.3.4, move that file away to start fresh, then run install.ps1 again. Or install the newest release: install.ps1 with no -Version.')
        Assert-That ($iT -ge 0 -and $i1 -gt $iT -and $i2 -gt $i1) 'R-IS6 the stderr of the check (it names tools.json), then the 2 lines of the script (TW24 proposal)' $r.Out
    }
    if (Want 'R-IS6 a tln before 0.0.3 answers the check with exit 2: the script goes on' $true) {
        $work = New-Case; $bin = Bin-Of $work; New-Item -ItemType Directory -Force -Path $bin | Out-Null
        Copy-Item -LiteralPath $Exe040 -Destination "$bin\tln.exe"
        $r = Run-File (New-Env $work $BaseUrl @{ TALON_YES = '1' }) @('-Version', '0.0.4')
        Assert-That ($r.Exit -eq 0 -and (Get-Sha "$bin\tln.exe") -eq (Get-Sha $ExeChk2) -and (Setup-Log $bin) -eq 'setup --yes' -and @(Check-Calls $bin).Count -eq 1) 'R-IS6 Q687 check exit 2: installed, setup --yes, exit 0' "exit $($r.Exit)`n$($r.Out)"
    }
    if (Want 'R-IS6 R-IS12 same sha256: no check' $true) {
        $work = New-Case; $bin = Bin-Of $work; $env1 = New-Env $work $BaseUrl @{ TALON_YES = '1' }
        $null = Run-File $env1 @('-Version', '0.3.1')
        Remove-Item -LiteralPath "$bin\calls.log" -Force -ErrorAction SilentlyContinue
        $r = Run-File $env1 @('-Version', '0.3.1')
        Assert-That ($r.Exit -eq 0 -and $r.Out -match '(?i)skip' -and @(Check-Calls $bin).Count -eq 0 -and (Setup-Log $bin) -eq 'setup --yes') 'R-IS6 R-IS12 same sha256: no setup --check, setup runs' "exit $($r.Exit)`n$($r.Out)`n$((Calls-Of $bin) -join "`n")"
    }

    # ================================================================ 5.1 and 7 facts (slice F) are printed above; the end
}
catch {
    if ("$_" -notin 'no python', 'no csc', 'csc failed', 'no server') { Bad "test.ps1 stopped: $_" $_.ScriptStackTrace }
}
finally {
    if ($script:Server) { try { $script:Server.Kill() } catch { } }
    Remove-Item -LiteralPath $Root -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output ("{0} passed, {1} failed" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 }
exit 0
