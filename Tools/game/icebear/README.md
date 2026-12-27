# 《本层须知》接入冰熊启动器

Windows 大版本用**同一份通过验收的成品**发布两条渠道。普通 `v...` Release 继续提供 ZIP 分卷；[冰熊启动器](https://github.com/IcebearHound/icebear-launcher/releases/latest)读取单独的 `floor-年.月.日.序号` Release。上传 ZIP 不会自动更新启动器。小改动只推源码。

## 从 ZIP 验收接着做

1. 按[工程说明](../../../README.md#发布大版本)完成 Godot 导出、独立启动、从菜单到设施的单人测试、双端联机与断线重连、ZIP 分卷、解压复测。保留原 ZIP 发布流程。**不要重新导出，也不要把清单补写到未验收的导出目录。**
2. 在 [Releases](https://github.com/IcebearHound/FloorProtocol/releases) 查看公开版与草稿，选更高的启动器版本。四段按数字比较，日期有效、序号从 1 开始、无前导零。不要把游戏版本或联机协议改成这个序号。
3. 复制[更新说明示例](更新说明示例.md)到仓库外的 `../launcher-notes.md`。UTF-8 首行写标题与 `build-manifest.json` 的完整游戏版本，第二行写「开发预览版 · 联机协议 101」和一句玩家能看到的变化（协议取实际值）。正文写操作、联机限制和存档兼容性。不要写本机路径、账号或凭据。

在仓库根目录用 PowerShell 执行。需要 Windows x64、.NET Framework 4.8、Python 3.11+ 和 Git；已装 Python 启动器可用 `py -3` 替换 `python`。远端操作沿用 ZIP 工具已登录的 GitHub CLI。程序从仓库内的 LauncherKit 源码临时编译打包器，不依赖外部工具包或预编译 EXE。玩家不用安装开发工具。

```powershell
# 目录与 ZIP 验收步骤相同；替换示例版本号和输出位置。
$channel = @(
  "../fp-volumes", "--installed", "../FloorProtocol",
  "--boot", "../fp-check/installed", "--notes", "../launcher-notes.md",
  "--version", "2026.12.28.1", "--output", "../fp-channel"
)
python -B -X utf8 Tools/game/Publish-Launcher.py @channel
```

默认 `check` 只在本地执行。它复用 [ZIP 发布检查](../Publish-GameRelease.py)，核对 PCK、源码提交、版本、协议、四项 QA、解压后启动报告和各卷内容，再打包并逐块解压核对每个文件。输出目录独立于游戏、ZIP 和源码；按首版规模额外预留至少 4 GiB。结果为 `floor-<版本>/floor.json` 以及从 `part-0000.ibp` 开始的连续分卷。

## 先验草稿，再推送玩家

```powershell
python -B -X utf8 Tools/game/Publish-Launcher.py @channel --mode stage --workers 4
```

看到 `All staged files verified` 后，检查 GitHub 草稿的提交、附件、预览标记和说明。用测试电脑的独立用户及空游戏库，选择「导入安装包」打开本次 `floor.json`，保留同目录所有分卷。确认能启动、读取测试旧档，并能和同版本 ZIP 玩家联机。仅内测时停在这里。通过后单独运行：

```powershell
python -B -X utf8 Tools/game/Publish-Launcher.py @channel --mode publish
```

`publish` 只发布已完整核验的草稿，核对标签提交、状态、附件大小和 GitHub 报告的 SHA-256。要只读复核已公开的渠道，改用 `--mode verify`。公开后再在未登录 GitHub 的测试机上「检查更新」，核对版本、协议、下载、启动与旧档。两条渠道均通过后再清理临时产物。启动器从最近 50 条公开发布中选最高的数字渠道号，包括预览版；草稿不可见。

- **中断或冲突：** 原输入不变时，重跑同一条命令会复核本地包；重新 `stage` 跳过摘要一致的附件。发现残卷、同名不同内容或版本冲突先停止排查，不覆盖。打包中断可换空输出目录；内容变化用更高序号。不要移动公开标签。
- **正式版：** 仅当游戏版本为三段纯数字且通过正式验收，去掉第二行的「开发预览版」，并为所有命令统一加 `--stable`。
- **回退：** 用上一个验收合格的 ZIP 和对应成品，以更高的渠道号重新分发，写明真实游戏版本和存档兼容性。删除 Release 不会让已安装的玩家降级。

## 游戏与安装器的边界

- 入口 `FloorProtocol.exe`，工作目录为其所在目录。只交付原始 PCK、EXE、运行时 DLL、`ASSET_CREDITS.md`、`licenses/` 和 `build-manifest.json`。不得包含项目、调试工具、日志、存档或启动器的 `.icebear.json`。原 ZIP 的六卷或启动器的 29 卷仅是[首版](https://github.com/IcebearHound/FloorProtocol/releases/tag/floor-2026.12.27.14)示例，卷数取实际输出。
- 保持 Godot 项目名和用户目录稳定。存档和设置使用 `user://`，以 `OS.get_user_data_dir()` 为准；改格式时由游戏备份、迁移，启动器仅回滚程序。
- [格式定义](src/Format.cs)和[打包器](tools/Pack.cs)来自 FloorProtocol-LauncherKit。schema 1 的每个文件独立做 Gear 分块（256 KiB 至 4 MiB，尾块可更小），原始 DEFLATE，分卷上限 96 MiB。保持导出顺序、工具和资源编码稳定，不另压缩或加密 PCK。清单记录文件、块和分卷的 SHA-256，不手改。若改入口、白名单或清单，先同步[发布工具](../Publish-Launcher.py)和启动器并发布兼容客户端。
- 可选镜像按 `<根地址>/floor-<版本>/part-0000.ibp` 原样托管。范围请求应返回 `206` 与准确的 `Content-Range`；只返回 `200` 时需要下载整卷。版本发现和清单摘要仍来自 GitHub。

## 改动安装格式或分发逻辑时的回归

在独立测试库中检查下列路径，不用真实玩家数据。工具本地回归：`python -B -X utf8 Tools/game/Test-Launcher.py`。

| 操作 | 通过条件 |
| --- | --- |
| 首装、更新 | 选库父目录，检查空间并安装到独立的 FloorProtocol 子目录；与 ZIP 逐文件一致。升级仅取缺失块，预留新 PCK 的临时空间。 |
| 暂停、退出、重启 | 暂停后停止传输，原版本、原位置继续时复用已收字节。 |
| 校验与修复 | 只破坏测试副本中的一个文件，修复后重新比对。 |
| 下载失败、替换中断 | 原版仍可用或重启后自动恢复旧文件和安装记录；不手删相邻的 `FloorProtocol.icebear`。 |
| 离线导入 | 可选清单加全部分卷；已知版本也可选完整 ZIP、首卷或解压的 EXE。缺卷、摘要错误不得完成替换。 |
| 卸载、重装 | 只移除清单文件，保留自建文件、设置和存档；有额外文件时换空目录重装。 |
