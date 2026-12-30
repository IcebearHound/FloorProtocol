# 人物网格与头像

游戏直接使用 `assets/cast_detail/<编号>.res` 和同目录下的八张共享纹理。修改眼睛、发型、衣服或手部后，先重建受影响的编号，再检查对话、转身和换装。单改着色器无需重建网格；外观改变时要更新头像。

## 本地重建

先按[开发引擎说明](../../../../Tools/game/GodotDevelopment.md)准备项目指定的 Godot 4.9.dev.1d0a6fe97，并用编辑器导入当前工程。解压 [Blender 4.5.9 Windows x64](https://download.blender.org/release/Blender4.5/blender-4.5.9-windows-x64.zip) 到仓库的 `Build/tools/`，使用自带的 Python 3.11.11 和 NumPy 1.26.4。安装在别处时，把 `FLOOR_CAST_PYTHON` 指向其中 `4.5/python/bin/python.exe` 的绝对路径。运行游戏不需要这些制作工具。

从 `Build/floor-protocol` 在 PowerShell 执行：

```powershell
$godot = "../tools/godot-4.9-dev-1d0a6fe97-fp12/windows-editor/godot.windows.editor.x86_64.exe"
# 例：只重建张阿姨、林护士、周师傅。省略 -- 及其后的编号即重建全部。
& $godot --headless --path . --script res://dev/bake_cast_detail.gd -- 29_Female 23_Female_Doctor 07

# 以下两步需要图形设备。输出目录可选。
$env:FLOOR_PROTOCOL_QA_DIR = "$PWD/../test-results/cast-studio"
& $godot --path . --script res://dev/qa_cast_detail.gd
& $godot --path . --script res://dev/generate_staff_grid.gd
```

让编辑器重新导入 `assets/textures/staff-grid.png`。选人界面的 108×108 方格、登记表的 58×55 裁切和手机的 56×57 裁切共用此图，格序跟随 `Cast.employees()`。验收时检查 `residents-0.webp`、`profile-0.webp`、`walk-0.webp` 和 `blink.webp`，尤其留意耳后发际线、眼皮闭合、领口和持物时的手腕。

## 现场对白与 101 递接

使用上述 Python 和 NumPy 运行 `& $env:FLOOR_CAST_PYTHON -B dev/cast/speech.py`，从工程内的原始单声道 PCM 重建 [speech_curves.gd](../../scripts/dialogue/speech_curves.gd)。更换录音时要同步重建。每秒取样 25 帧，每帧的两个 4 位分量分别表示开口和收唇。它们是频带能量估计，不是逐字音素标注。播放时按实际语音播放头插值；只有绑定在场人物的单段录音驱动嘴形，电话、喇叭和回放不会借用附近人脸。

用图形后端运行 `& $godot --path . --script res://dev/qa_101_portrait.gd`。和上文一样可指定图片输出目录。比较 `address.webp` → `offer.webp` 的视线和手腕、`hands.webp` 的袖口和钥匙、`line.webp` 的开口。路口实景仍由 `qa_first_offer.gd` 从 D1-02 检查点走到 D1-03。

## 路口、猫眼和医院

重建 07、29_Female、23_Female_Doctor 或 24_Female_Doctor 后，再运行 `& $godot --headless --path . --script res://dev/bake_trades.gd`。量具按原上衣的三角面插值骨骼权重。软织带逐点贴身，别针、线缆测试仪和怀表各用一个固定点。产物在 `assets/cast_detail/trades/`。只有剧情人物佩戴这些物件；同一外观的队友不佩戴。

用独立目录运行 `dev/qa_trade_fit.gd` 看四人的正面、细节和侧向行走。检查 `double_bell-detail.webp`：两枚听头共用一根墨绿软管，两端都不能有耳塞。只改这件道具时，在烘焙命令末尾加 `-- double_bell`。北窗和错误的队伍用同一副；医院里的林护士仍戴怀表。用连续流程的 D1-02 存档运行 `dev/qa_gardenia.gd`，终点设为 D1-03。对照路口和门外的白花，检查按住 Shift 贴近、松手、Q 离开都不替玩家作答。

## 小满披萨到东门的跑姿

使用 [100STYLE 原始 60 Hz BVH](https://zenodo.org/records/8127870)（Ian Mason，CC BY 4.0）。从 `100STYLE.zip` 取出 Neutral、CrowdAvoidance、Rushed、Angry、Followed 五种风格的 `*_FR.bvh`，保留原文件名。无需全量解包或把素材放入工程。

在独立的 Python 3.10 环境安装 `numpy==1.26.4 scipy==1.15.3`，从工程根目录运行 `python dev/cast/bake_retreat.py <动捕目录>`。输出 `assets/after_hours/escape_*.tres`。裁切帧号、衔接和摆臂在脚本里；[骨架适配](../../scripts/campaign/retreat_take.gd)按每人的静止姿态和实际腿长换算步幅。[街口居民](../../scripts/campaign/east_retreat.gd)由主机沿街移动，[东门汇入的人群](../../scripts/campaign/east_arrivals.gd)只在该镜头按行进距离采样，不参与门锁判定。

## 标定与数据

- [fits.json](fits.json) 的键是原文件名去掉 `Character_` 的部分。`ring` 记录原网格一侧从前到后的颈圈高度。`shape` 依次是头宽、头高缩放，下颌、面颊、鼻梁偏移，眼睑开度比例，颈部半径和眼高。站姿空间以毫米计，+Y 向上、+Z 朝前。
- `tailor` 选择面部图集：0–5 用 plates_0，6–21 用 plates_1，从 22 起每 20 人依次用 plates_4、5、6。`landmarks` 为眼中点 x、y，半瞳距，鼻底 y、唇缝 y，均为整张图上的像素。`panel` 默认与 `tailor` 相同，服装分别用 plates_2、3、7，−1 保留原衣料。图集以带 mipmap 的 Godot 纹理保存。
- [bind.gd](bind.gd) 读取各自骨架的静止姿态，调用 [build.py](build.py) 拟合后还原到原蒙皮空间。保留 `portrait` 表面的 `CUSTOM0`（眼睑和嘴唇）、头骨局部坐标的 `lip_socket`（进食和说话）和 `garment` 表面的蒙皮（手部定位）。换衣服只改材质。
- [anatomy.npz](anatomy.npz) 已包含两套中性头颈和手部输入。只有更换基网格时才需重新提取：[素材来源](../../ASSET_CREDITS.md#近景人物--assetscast_detail)。解压 1.4.1 素材包，使用 Blender 4.5.9 执行 `blender.exe -b --factory-startup --disable-autoexec --python-exit-code 1 -P dev/cast/extract.py -- 路径/human_base_meshes_bundle.blend`。轮廓索引和腕部切面依赖该版本的拓扑。
