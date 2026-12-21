# Codex browser proxy fix for Windows

English · [简体中文](README.zh-CN.md) · [MIT](LICENSE)

If Codex can list Edge tabs but page reads time out with `nodeRepl.fetch request failed`, check whether the browser helper can reach your proxy. This community workaround targets the Windows build that launches `node_repl.exe --require-browser-access`.

**Scope:** the user-level `CODEX_NODE_REPL_PATH` setting routes all participating Codex Node services through a small launcher. Only browser launches get new proxy settings. An incompatible launcher can affect other tools too. Review [the source](BrowserProxy.cs) and [installer](Proxy.ps1) before installing. Use a trusted local HTTP proxy and follow your network policy.

## Quick start

1. Use Windows x64, Windows PowerShell 5.1 and the .NET Framework 4.x compiler. Enable the Codex browser plugin and use it once so its configuration exists.
2. Clone this repository or extract the source ZIP. Start your HTTP or mixed proxy on `127.0.0.1:7890`. A SOCKS-only port will not work.
3. Fully quit Codex. Double-click **Install.cmd** or run one of the following commands from the extracted directory. The installer compiles locally and refuses to overwrite existing runtime overrides.
4. Reopen Codex from its usual icon. Ask it to open a page in Edge and read a visible heading.

```powershell
.\Install.cmd                 # default 7890
.\Install.cmd -Port 8899      # alternative port, choose one
```

## Verify after a restart

Run this in a separate PowerShell window during a page read. Look for the configured port. A live connection gives stronger evidence than a successful tab listing. Short connections can disappear between samples.

```powershell
$ids = Get-CimInstance Win32_Process -Filter "Name='node_repl.exe'" |
    Where-Object CommandLine -Match 'require-browser-access' |
    Select-Object -ExpandProperty ProcessId
Get-NetTCPConnection -State Established |
    Where-Object { $_.OwningProcess -in $ids -and $_.RemoteAddress -eq '127.0.0.1' } |
    Select-Object OwningProcess, RemoteAddress, RemotePort
```

## Why this works

On my machine Codex regenerated the plugin configuration at startup. Edits to the generated JSON and a user-level server entry did not survive. The desktop app did honor the runtime path override. The launcher locates the bundled executable using paths supplied by Codex, forwards arguments and waits for its exit code. It sets `HTTP_PROXY`, `HTTPS_PROXY`, `ALL_PROXY`, `NODE_USE_ENV_PROXY=1` and a loopback-only `NO_PROXY` for the browser child, replacing any existing bypass list there. Browser settings, system proxy and app files stay unchanged.

**One field test** on Windows 11 x64, Codex Desktop 26.1215.5372.0 and Edge: an earlier direct run took 22.958 s from new tab to page snapshot. After a full restart with the original 7890 prototype, the helper connected to the local port and the same task took 2.134 s. Both timings exclude initialization. These were individual observations under varying network conditions. The configurable version here was tested locally for compilation, argument handling and simulated installation.

## Troubleshooting and removal

- **Check before installing** with `powershell.exe -NoProfile -File .\Proxy.ps1 -Action Test`. Use `-Action Status` after installation. [Test.ps1](Test.ps1) exercises a simulated settings store and needs a local compatible Codex installation.
- **No connection** — confirm the listener and port, fully exit the tray app and relaunch. Check the browser extension if Edge is missing. Sandbox launch failures require separate diagnosis.
- **Existing override** — identify its owner before proceeding. This installer leaves other overrides alone. If script execution is restricted, follow your administrator’s policy.
- **Rollback or change ports** — quit Codex and run **Uninstall.cmd**. It clears the matching user setting and removes the executable in `%USERPROFILE%\.codex\browser-proxy-fix`. Open a fresh shell before reinstalling. If scripts are unavailable, remove only the user variable pointing to that executable via Windows Environment Variables, then restart the app.
- **After updates** — runtime paths and flags are version-dependent. Uninstall if tools stop starting. No official compatibility guarantee.

Related reports: [openai/codex#44364](https://github.com/openai/codex/issues/44364) and [#42454](https://github.com/openai/codex/issues/42454).
