# 《本层须知》白熊启动器

## 离线更新

「回潮」对应游戏 **0.19.1-dev.20261229**、启动器版本 **2026.12.29.21**、联机协议 **109**。房主和队员请一起更新。

白熊启动器 1.2.4 检查更新失败时会沿用本机清单。若已显示 `2026.12.29.21`，直接看第 3 步。版本更高时不要回退。

1. 保存并退出游戏，完全退出启动器。将 [0.19.1 官方清单](https://github.com/IcebearHound/FloorProtocol/releases/download/floor-2026.12.29.21/floor.json) 另存为 `floor-latest.json`。无法访问 GitHub 时，使用发布者提供的离线修复包里的同名文件。
2. 按 **Win + R**，输入 `%LOCALAPPDATA%\IcebearLauncher` 并回车。如有同名文件，先备份到别处，再将新清单复制到这个文件夹。重开启动器，选择《本层须知》，确认可用版本为 `2026.12.29.21`。
3. 点击「导入安装包」，按下面的说明选好游戏文件，再点「开始导入」。不要选清单修复包本身。

- [Windows ZIP 分卷](https://github.com/IcebearHound/FloorProtocol/releases/tag/v0.19.1-dev.20261229)：六卷放在同一目录，打开 `.zip.001`。
- [启动器分卷](https://github.com/IcebearHound/FloorProtocol/releases/tag/floor-2026.12.29.21)：把 `floor.json` 和全部 30 个 `.ibp` 放在一起，保留原名，打开 `floor.json`。
- 完整游戏包：选择 `FloorProtocol-0.19.1-dev.20261229-Win64-QQ.zip`。

启动器里旧的 QQ 闪传链接仍是 **0.17.1**（协议 105）。要玩「回潮」，请用上面的游戏分卷或同版本的完整 ZIP。

## 发布同版游戏文件

含「樱花一键联机」的版本还须带上游戏同目录的 `FloorSakura.exe` 和 `licenses/FloorSakura/`。打包工具的 `src/Format.cs` 已单独允许这个文件名。首次发布前，在白熊启动器客户端同步该规则，并用整包验证导入和启动；不支持该文件名的旧启动器会拒绝新清单。游戏入口仍为 `FloorProtocol.exe`。

保留原 ZIP 分卷，将同版 ZIP 解压到独立目录，让 `FloorProtocol.exe`、`FloorProtocol.pck`、运行时 DLL、`build-manifest.json`、`ASSET_CREDITS.md` 和 `licenses/` 位于同一层。

用 [Publish-Launcher.py](../Publish-Launcher.py) 将该目录打包到游戏目录之外，生成 `floor.json` 和全部 `part-XXXX.ibp` 分卷。

白熊启动器（原冰熊启动器）按 `年.月.日.序号` 判断升级。换了游戏包就要提高编号，包括同日热修。比如 0.17.0 已通过 QQ 闪传提供 `2026.12.28.17`，即使没有同号 GitHub 标签，0.17.1 也要用 `2026.12.28.18` 或更高编号。

1. 将清单和分卷原样上传到同一个 `floor-年.月.日.序号` GitHub Release，先用 `--mode stage` 上传。完成安装验证后，发布可玩 ZIP，再用 `--mode publish --sync-index` 发布启动器分卷并更新白熊 1.3.2 起使用的备用索引 `channels/floor.json`。GitHub 的「Latest」保留给可玩 ZIP。两步都会检查 GitHub 和 QQ 闪传已使用的编号。
2. 用 `--mode verify --sync-index` 只读核对公开清单、分卷和备用索引。若发布后索引更新中断，可以用原参数重试发布；工具不覆盖同号不同内容或更高编号的索引。仅在 QQ 闪传已上传并核对同版文件时，才更换 `qq-flash.json` 中 `games.floor` 的链接和编号。
3. 需要给无法访问 GitHub 的玩家提供离线清单时，复制**已发布并核对过的** `floor.json`，只将副本改名为 `floor-latest.json`，与导入说明放在一起分发。保留发行目录原文件名。确认完整游戏 ZIP 可以按这份清单导入，再更新本页的版本和链接。
