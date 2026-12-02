# Does irm return a cut body? Prints the length got and the error, if any.
param([int] $Port, [int] $Full)
foreach ($p in 'full','cl','chunk','close') {
    try { $r = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/$p" -UseBasicParsing; "{0}: got {1} of {2} chars, no error" -f $p, ([string]$r).Length, $Full }
    catch { "{0}: ERROR {1}" -f $p, $_.Exception.Message }
}
$PSVersionTable.PSVersion.ToString()
