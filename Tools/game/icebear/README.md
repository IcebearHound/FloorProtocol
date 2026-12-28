# 《本层须知》冰熊启动器文件部署

保留原 ZIP 分卷，将同版 ZIP 解压到独立目录，让 `FloorProtocol.exe`、`FloorProtocol.pck`、运行时 DLL、`build-manifest.json`、`ASSET_CREDITS.md` 和 `licenses/` 位于同一层。

用 [Publish-Launcher.py](../Publish-Launcher.py) 将该目录打包到游戏目录之外，生成 `floor.json` 和全部 `part-XXXX.ibp` 分卷。

白熊启动器（原冰熊启动器）按 `年.月.日.序号` 判断升级。换了游戏包就要提高编号，包括同日热修。比如 0.17.0 已通过 QQ 闪传提供 `2026.12.28.17`，即使没有同号 GitHub 标签，0.17.1 也要用 `2026.12.28.18` 或更高编号。

1. 将清单和分卷原样上传到同一个 `floor-年.月.日.序号` GitHub Release，先用 `--mode stage` 上传，再用 `--mode publish` 发布。两步都会检查 GitHub 和 QQ 闪传已使用的编号。
2. 确认新清单公开可读后，再把 `IcebearHound/icebear-launcher` 的 `qq-flash.json` 中 `games.floor` 指向同一游戏包和编号。只换链接不会触发升级。
