# 《本层须知》白熊启动器

## 离线更新

白熊启动器 1.2.4 在版本检查失败时会保留本机清单。第一次离线打开时，它可能只显示 `2026.12.28.17`（游戏 0.17.0）。**0.17.1 对应 `2026.12.28.18`，联机协议 105。**

已经显示 `.18` 的玩家直接看第 3 步。更高版本不要回退。

1. 保存并退出游戏，完全退出启动器。将 [0.17.1 官方清单](https://github.com/IcebearHound/FloorProtocol/releases/download/floor-2026.12.28.18/floor.json) 另存为 `floor-latest.json`。如果无法访问 GitHub，请使用发布者提供的离线修复包中的同名文件。
2. 按 **Win + R**，输入 `%LOCALAPPDATA%\IcebearLauncher` 并回车。将清单复制到这个文件夹。如果已有同名文件，先将旧文件备份到其他位置。重新打开启动器，选择《本层须知》，确认可用版本是 `2026.12.28.18`。
3. 点击「导入安装包」，选择 [QQ 闪传完整游戏 ZIP](https://qfile.qq.com/q/pB3cWla4zQ)（`FloorProtocol-0.17.1-dev.20261228-Win64-QQ.zip`），点「开始导入」。这里选游戏 ZIP，不选清单或修复包。即使还显示「部分来源不可用」，也能离线导入。

只从官方渠道获取清单和游戏包。闪传分享失效时，可改用 [Windows 分卷](https://github.com/IcebearHound/FloorProtocol/releases/tag/v0.17.1-dev.20261228)，下载全部分卷后选择 `.zip.001`。

## 发布同版游戏文件

保留原 ZIP 分卷，将同版 ZIP 解压到独立目录，让 `FloorProtocol.exe`、`FloorProtocol.pck`、运行时 DLL、`build-manifest.json`、`ASSET_CREDITS.md` 和 `licenses/` 位于同一层。

用 [Publish-Launcher.py](../Publish-Launcher.py) 将该目录打包到游戏目录之外，生成 `floor.json` 和全部 `part-XXXX.ibp` 分卷。

白熊启动器（原冰熊启动器）按 `年.月.日.序号` 判断升级。换了游戏包就要提高编号，包括同日热修。比如 0.17.0 已通过 QQ 闪传提供 `2026.12.28.17`，即使没有同号 GitHub 标签，0.17.1 也要用 `2026.12.28.18` 或更高编号。

1. 将清单和分卷原样上传到同一个 `floor-年.月.日.序号` GitHub Release，先用 `--mode stage` 上传，再用 `--mode publish` 发布。两步都会检查 GitHub 和 QQ 闪传已使用的编号。
2. 确认新清单公开可读后，再把 `IcebearHound/icebear-launcher` 的 `qq-flash.json` 中 `games.floor` 指向同一游戏包和编号。只换链接不会触发升级。
3. 需要给无法访问 GitHub 的玩家提供离线清单时，复制**已发布并核对过的** `floor.json`，只将副本改名为 `floor-latest.json`，与导入说明放在一起分发。保留发行目录原文件名。确认完整游戏 ZIP 可以按这份清单导入，再更新本页的版本和链接。
