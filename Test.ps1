# Offline lifecycle test. Replace only the settings backend and installation directory.
$ErrorActionPreference = 'Stop'
$source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Proxy.ps1'))
$root = Join-Path $PSScriptRoot ([guid]::NewGuid().ToString('N'))
$script = Join-Path $root 'Proxy.ps1'
$source = $source.Replace("Join-Path `$HOME '.codex\browser-proxy-fix'","Join-Path `$PSScriptRoot 'fixture'")
$source = $source.Replace("[Environment]::GetEnvironmentVariable(`$key,'User')",'$global:fixtureSetting')
$source = $source.Replace("[Environment]::SetEnvironmentVariable(`$key,`$exe,'User')",'$global:fixtureSetting = $exe')
$source = $source.Replace("[Environment]::SetEnvironmentVariable(`$key,`$null,'User')",'$global:fixtureSetting = $null')
if ($source -match 'EnvironmentVariable|browser-proxy-fix') { throw 'Fixture isolation failed' }
$previous = $env:CODEX_NODE_REPL_PATH
$global:fixtureSetting = $null
New-Item -ItemType Directory -Path $root | Out-Null
$cs = Join-Path $root 'BrowserProxy.cs'
$fixture = Join-Path $root 'fixture'
try {
    $env:CODEX_NODE_REPL_PATH = $null
    Copy-Item (Join-Path $PSScriptRoot 'BrowserProxy.cs') $cs
    [IO.File]::WriteAllText($script,$source)
    & $script -Action Install
    if (!(Test-Path -LiteralPath $global:fixtureSetting)) { throw 'Missing installation' }
    & $script -Action Status
    try { & $script -Action Install; throw 'Duplicate installation allowed' }
    catch { if ($_.Exception.Message -notlike 'Existing runtime*') { throw } }
    & $script -Action Uninstall
    if ($global:fixtureSetting -or (Test-Path "$fixture\BrowserProxy.exe")) { throw 'Rollback failed' }
    Write-Host 'PASS: mock install, status, conflict and uninstall'
} finally {
    $env:CODEX_NODE_REPL_PATH = $previous
    Remove-Variable fixtureSetting -Scope Global
    Remove-Item -LiteralPath $cs,$script
    if (Test-Path $fixture) { [IO.Directory]::Delete($fixture) }
    [IO.Directory]::Delete($root)
}
