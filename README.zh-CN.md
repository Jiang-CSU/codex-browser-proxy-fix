# Windows 版 Codex 浏览器代理修复

[English](README.md) · 简体中文 · [MIT 许可证](LICENSE)

如果 Codex 能列出 Edge 标签页，读取网页却频繁超时或报 `nodeRepl.fetch request failed`，可以检查浏览器控制进程是否连接了代理。本方案适用于使用 `node_repl.exe --require-browser-access` 的 Windows 版本。

**影响范围**　用户变量 `CODEX_NODE_REPL_PATH` 会让所有使用该入口的 Codex Node 服务经过包装程序。只有带浏览器参数的进程会被设置代理，但入口失效也可能影响其他工具。安装前请检查[源代码](BrowserProxy.cs)和[安装脚本](Proxy.ps1)，使用可信的本地 HTTP 代理并遵守所在网络的规定。

## 安装

1. 需要 Windows x64、Windows PowerShell 5.1 和 .NET Framework 4.x 编译器。先启用并使用一次 Codex 浏览器插件，确保它生成了配置文件。
2. 克隆仓库或解压源码 ZIP。启动本地代理，确认 HTTP 或混合端口。默认使用 `127.0.0.1:7890`，不支持纯 SOCKS 端口。
3. 从托盘完全退出 Codex。双击 **Install.cmd**，或在源码目录中任选下面一条命令。程序会在本地编译，遇到已有的运行时设置会停止。
4. 点原来的图标启动 Codex，让它用 Edge 打开网页并读取可见标题。

```powershell
.\Install.cmd                 # 默认 7890
.\Install.cmd -Port 8899      # 自定义端口
```

## 重启后验证

读取页面时，在另一个 PowerShell 窗口运行以下命令。检查输出中的远程端口是否和代理端口一致。短连接可能在两次采样间消失，仅列出标签页不足以证明代理生效。

```powershell
$ids = Get-CimInstance Win32_Process -Filter "Name='node_repl.exe'" |
    Where-Object CommandLine -Match 'require-browser-access' |
    Select-Object -ExpandProperty ProcessId
Get-NetTCPConnection -State Established |
    Where-Object { $_.OwningProcess -in $ids -and $_.RemoteAddress -eq '127.0.0.1' } |
    Select-Object OwningProcess, RemoteAddress, RemotePort
```

## 原理和实测

在我的电脑上，Codex 启动时会重建插件配置。修改生成的 JSON 和用户配置中的服务条目都没能跨重启保留。应用启动时仍会读取运行时路径变量，因此可以在官方进程启动前设置代理。

包装程序根据 Codex 提供的路径定位官方程序，转发参数，等待它退出并返回退出码。浏览器子进程会得到 `HTTP_PROXY`、`HTTPS_PROXY`、`ALL_PROXY` 和 `NODE_USE_ENV_PROXY=1`。它原有的 `NO_PROXY` 会被本机回环地址列表替换。系统代理、浏览器设置和安装包均保持原样。

在 Windows 11 x64、Codex Desktop 26.1215.5372.0 和 Edge 上，从新建标签页到获取页面快照，直连时一次耗时 22.958 秒。使用固定端口 7890 的原型完全重启后，监测到控制进程连接本地代理，另一次耗时 2.134 秒。两次均不含初始化。网络状况可能变化，这组单次记录仅供参考。仓库中的可配置版本已在本地测试编译、参数传递和模拟安装流程。

## 排障与卸载

- **安装前自检**　运行 `powershell.exe -NoProfile -File .\Proxy.ps1 -Action Test`。安装后可用 `-Action Status`。另有 [Test.ps1](Test.ps1) 使用模拟设置测试安装和卸载，需要兼容的本机 Codex。
- **没有代理连接**　核对监听端口，确认托盘程序已完全退出再重开。找不到 Edge 时检查扩展。沙箱启动失败需要另外排查。
- **已有入口设置**　先确认原有设置的用途。安装器不会覆盖它。如果脚本执行受限，请遵循管理员策略。
- **卸载或换端口**　退出 Codex，双击 **Uninstall.cmd**。它会清除匹配的用户变量，并删除 `%USERPROFILE%\.codex\browser-proxy-fix` 下的程序。重新安装前请新开终端。如果脚本不可用，可在 Windows 环境变量中仅删除指向该程序的用户变量，再重启应用。
- **更新后无法启动工具**　请先卸载。路径和参数可能随版本变化，这是社区方案，无法保证后续版本兼容。

相关讨论见 [openai/codex#44364](https://github.com/openai/codex/issues/44364) 和 [#42454](https://github.com/openai/codex/issues/42454)。
