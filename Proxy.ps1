[CmdletBinding()]
param(
    [ValidateSet('Install','Uninstall','Test','Status')]
    [string]$Action = 'Install',
    [ValidateRange(1,65535)][int]$Port = 7890
)
$ErrorActionPreference = 'Stop'
$key = 'CODEX_NODE_REPL_PATH'
$dir = Join-Path $HOME '.codex\browser-proxy-fix'
$exe = Join-Path $dir 'BrowserProxy.exe'
$current = [Environment]::GetEnvironmentVariable($key,'User')
function Test-Wrapper([string]$File) {
    $oldNode = $env:NODE_REPL_NODE_PATH
    $oldProxy = $env:HTTPS_PROXY
    try {
        $plugin = Join-Path $HOME '.codex\plugins\cache\openai-bundled\unified-computer-use'
        $config = Get-ChildItem "$plugin\*\.mcp.json" -Force -File |
            Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
        if (!$config) { throw 'Enable browser control in Codex and open it once first.' }
        $server = (ConvertFrom-Json ([IO.File]::ReadAllText($config.FullName))).mcpServers.cua_repl
        if ($server.args -notcontains '--require-browser-access') { throw 'Unsupported browser launcher.' }
        $env:NODE_REPL_NODE_PATH = $server.env.NODE_REPL_NODE_PATH
        $env:HTTPS_PROXY = $null
        $normal = & $File --proxy-self-test
        $browser = & $File --require-browser-access --proxy-self-test
        if ($normal -ne 'browser=False localProxy=False' -or $browser -ne 'browser=True localProxy=True') {
            throw 'Proxy scope test failed.'
        }
        & $File --require-browser-access --help | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Runtime launch failed.' }
        Write-Host 'Passed: proxy scope and runtime launch. Verify live traffic separately.'
    } finally {
        $env:NODE_REPL_NODE_PATH = $oldNode
        $env:HTTPS_PROXY = $oldProxy
    }
}
if ($Action -eq 'Status') {
    if ($current -eq $exe) { Test-Wrapper $exe }
    elseif ($current) { Write-Host 'A different runtime override is configured.' }
    else { Write-Host 'No user override.' }
    return
}
if ($Action -eq 'Uninstall') {
    if ($current -ne $exe) { throw 'No matching installation. Nothing changed.' }
    [Environment]::SetEnvironmentVariable($key,$null,'User')
    if ([Environment]::GetEnvironmentVariable($key,'User')) { throw 'Could not clear override.' }
    if (Test-Path -LiteralPath $exe) { Remove-Item -LiteralPath $exe }
    Write-Host 'Removed. Restart Codex.'
    return
}
if ($Action -eq 'Install' -and ($current -or $env:CODEX_NODE_REPL_PATH -or (Test-Path -LiteralPath $exe))) {
    throw 'Existing runtime override or executable found. No overwrite. See README.'
}
$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
$src = Join-Path $work 'BrowserProxy.cs'
$bin = Join-Path $work 'BrowserProxy.exe'
try {
    $code = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'BrowserProxy.cs'))
    [IO.File]::WriteAllText($src,$code.Replace('__PORT__',"$Port"))
    $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    & $compiler /nologo /platform:x64 "/out:$bin" $src
    if ($LASTEXITCODE -ne 0) { throw 'Local build failed.' }
    Test-Wrapper $bin
    if ($Action -eq 'Test') { return }
    if (!(Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    if ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Linked target directory.' }
    [IO.File]::Copy($bin,$exe,$false)
    try {
        if ([Environment]::GetEnvironmentVariable($key,'User')) { throw 'Runtime setting changed.' }
        [Environment]::SetEnvironmentVariable($key,$exe,'User')
        if ([Environment]::GetEnvironmentVariable($key,'User') -ne $exe) { throw 'Cannot verify setting.' }
    } catch {
        if ([Environment]::GetEnvironmentVariable($key,'User') -ne $exe) { Remove-Item -LiteralPath $exe }
        throw
    }
    Write-Host "Installed for this user. Proxy 127.0.0.1:$Port. Fully quit and reopen Codex."
} finally {
    foreach ($file in @($src,$bin)) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file } }
    [IO.Directory]::Delete($work)
}
