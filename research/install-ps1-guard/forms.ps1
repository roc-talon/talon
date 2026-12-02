param([string] $Script)
$env:LOCALAPPDATA = "$PWD/lad"; $env:TALON_DOWNLOAD_BASE = 'http://127.0.0.1:9'; $env:TALON_YES = '1'; $env:CI = 'true'; $env:PROCESSOR_ARCHITECTURE = 'AMD64'
$t = Get-Content -Raw $Script
'--- scriptblock -Version form'
try { & ([scriptblock]::Create($t)) -Version 1.2.3 } catch { "caught: $($_.Exception.Message)" }
'--- iex form: EAP before/after'
"before: $ErrorActionPreference"
try { iex $t } catch { "caught: $($_.Exception.Message)" }
"after: $ErrorActionPreference"
'--- iex of text cut at "Install-Tal"'
$cut = $t.Substring(0, $t.LastIndexOf('Install-Talon') + 11)
$cut.Substring($cut.Length - 20)
try { iex $cut } catch { "caught: $($_.Exception.Message)" }
