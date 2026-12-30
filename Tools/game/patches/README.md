# 独立 ZIP 版小补丁

例如只修一条剧情和一处物品逻辑，在仓库根目录用 Python 3.11+ 执行（示例路径需换成实际底包）：

```powershell
py -3 Tools/game/patches/build.py --base D:\Releases\FloorProtocol --project Build/floor-protocol --id fix01 --out D:\Releases\fix01.zip --file data/five_day_events.json --file scripts/campaign/item_catalog.gd
```

- 底包用**已发布 ZIP 的干净解压目录**，包含原 EXE、DLL、授权文件和独立 PCK。只支持项目 five-day-original-v6-preview 的未加密 PCK v4（flags=2），不要求底包提前装插件。相同版本号不同构建不可混用。建议每次从同一原版生成累计补丁，列全相对原版的改动，使用新 ID 和新输出文件。
- 从对应源码版本修改，只列出已有的 data/*.json、scripts/*.gd（含子目录）。JSON 验证语法；脚本替换完整文件，**补丁内是明文**。编译脚本不能按源文本判定是否有变化，仅列必要文件。安装后索引改指向新脚本，不再使用对应的 .remap 和 .gdc。仅检查部分字面量依赖，不会编译或自动追踪依赖。
- 不改 scripts/game.gd、版本、协议、存档格式、全局类注册、导入资产、场景或预烘焙内容。涉及这些改动、增加文件或更换引擎时仍走完整发行。补丁不更改联机握手，联机双方必须手动保持补丁一致。
- 生成器读一遍底包计算完整性校验，不运行 Godot。ZIP 包含替换内容、重建的索引、文件校验清单和安装脚本，不含底包。补丁 ID 记录在新目录的 patch-manifest.json，不沿用底包的验收证明。工具不会上传或更新启动器。

## 给玩家

只从可信发布渠道取得补丁。退出游戏，在独立 ZIP 版的 FloorProtocol.exe 旁解压出 Patch-fix01 文件夹，双击里面的 Install.cmd。需要 Windows PowerShell 允许本地脚本运行、游戏上级目录可写，并预留一份完整游戏的空间。不要放进启动器管理目录。若系统阻止脚本，请改用完整可信发行包。

完成后运行原游戏目录**旁边**的 FloorProtocol-fix01/FloorProtocol.exe。安装程序核对原包、运行文件和生成结果，校验失败不会替换原版，也不会覆盖同名目录。回退直接打开原版 EXE。安装不动存档，但两个版本运行时可能共用存档，试玩前请备份。

## 验收

`py -B Tools/game/patches/test_patch.py -v` 使用临时模拟 PCK 和不可执行样本，调用 Windows PowerShell 安装并用项目读包器复核。正式分发前由主会话在实际底包验证：原版和补丁版分别用隔离存档启动，检查改动的剧情、物品、读档与相关联机路径，再回到原版复查。
