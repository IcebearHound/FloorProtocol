# 《本层须知》冰熊启动器文件部署

保留原 ZIP 分卷，将同版 ZIP 解压到独立目录，让 `FloorProtocol.exe`、`FloorProtocol.pck`、运行时 DLL、`build-manifest.json`、`ASSET_CREDITS.md` 和 `licenses/` 位于同一层。

用 [Publish-Launcher.py](../Publish-Launcher.py) 将该目录打包到游戏目录之外，生成 `floor.json` 和全部 `part-XXXX.ibp` 分卷。

将清单和分卷原样上传到同一个 `floor-年.月.日.序号` GitHub Release，先用 `--mode stage` 上传，再用 `--mode publish` 发布。
