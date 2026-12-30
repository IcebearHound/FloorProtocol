# 人物网格与头像

游戏直接使用 `assets/cast_detail/<编号>.res` 和同目录下的八张共享纹理。修改眼睛、发型、衣服或手部后，先重建受影响的编号，再检查对话、转身和换装。单改着色器无需重建网格；外观改变时要更新头像。

## 本地重建

先按[开发引擎说明](../../../../Tools/game/GodotDevelopment.md)准备项目指定的 Godot 4.9.dev.1d0a6fe97，并用编辑器导入当前工程。解压 [Blender 4.5.9 Windows x64](https://download.blender.org/release/Blender4.5/blender-4.5.9-windows-x64.zip) 到仓库的 `Build/tools/`，使用自带的 Python 3.11.11 和 NumPy 1.26.4。安装在别处时，把 `FLOOR_CAST_PYTHON` 指向其中 `4.5/python/bin/python.exe` 的绝对路径。运行游戏不需要这些制作工具。

从 `Build/floor-protocol` 在 PowerShell 执行：

```powershell
$godot = "../tools/godot-4.9-dev-1d0a6fe97-fp14/windows-editor/godot.windows.editor.x86_64.exe"
# 例：只重建张阿姨、林护士、周师傅。省略 -- 及其后的编号即重建全部。
& $godot --headless --path . --script res://dev/bake_cast_detail.gd -- 29_Female 23_Female_Doctor 07

# 以下两步需要图形设备。输出目录可选。
$env:FLOOR_PROTOCOL_QA_DIR = "$PWD/../test-results/cast-studio"
& $godot --path . --script res://dev/qa_cast_detail.gd
& $godot --path . --script res://dev/generate_staff_grid.gd
```

让编辑器重新导入 `assets/textures/staff-grid.png`。选人界面的 108×108 方格、登记表的 58×55 裁切和手机的 56×57 裁切共用此图，格序跟随 `Cast.employees()`。验收时检查 `residents-0.webp`、`profile-0.webp`、`walk-0.webp` 和 `blink.webp`，尤其留意耳后发际线、眼皮闭合、领口和持物时的手腕。

## 现场对白与 101 递接

使用上述 Python 和 NumPy 运行 `& $env:FLOOR_CAST_PYTHON -B dev/cast/speech.py`，从工程内的原始单声道 PCM 重建 [speech_curves.gd](../../scripts/dialogue/speech_curves.gd)。更换录音时要同步重建。每秒取样 25 帧，每帧的两个 4 位分量分别表示开口和收唇。它们是频带能量估计，不是逐字音素标注。

播放时按实际语音播放头插值。社区柜台、住户和 SAFE-07 服务人员按岗位或明确的说话人绑定；登记号、维修尾号按各段音频的实际时长切换嘴形。夜班前台的四种来访员工声线走同一个位置声源，切到值班登记时立即闭口。电话、喇叭和仅供取景的邻近人物不借用口型。

用图形后端运行 `& $godot --path . --script res://dev/qa_101_portrait.gd`。和上文一样可指定图片输出目录。比较 `address.webp` → `offer.webp` 的视线和手腕、`hands.webp` 的袖口和钥匙、`line.webp` 的开口。路口实景仍由 `qa_first_offer.gd` 从 D1-02 检查点走到 D1-03。

## 路口、猫眼和医院

重建 07、29_Female、23_Female_Doctor 或 24_Female_Doctor 后，再运行 `& $godot --headless --path . --script res://dev/bake_trades.gd`。量具按原上衣的三角面插值骨骼权重。软织带逐点贴身，别针、线缆测试仪和怀表各用一个固定点。产物在 `assets/cast_detail/trades/`。只有剧情人物佩戴这些物件；同一外观的队友不佩戴。

用独立目录运行 `dev/qa_trade_fit.gd` 看四人的正面、细节和侧向行走。检查 `double_bell-detail.webp`：两枚听头共用一根墨绿软管，两端都不能有耳塞。只改这件道具时，在烘焙命令末尾加 `-- double_bell`。北窗和错误的队伍用同一副；医院里的林护士仍戴怀表。用连续流程的 D1-02 存档运行 `dev/qa_gardenia.gd`，终点设为 D1-03。对照路口和门外的白花，检查按住 Shift 贴近、松手、Q 离开都不替玩家作答。

## 玩家与人形 NPC 的 100STYLE 动作

游戏直接加载 [原地动作库](../../assets/motion/100style.tres)。[裁切表和转换脚本](../import_100style.py) 中的 `CUTS` 指定每个源文件与起止帧。更新动作库时，从 [Ian Mason 的 100STYLE 原始压缩包](https://zenodo.org/records/8127870) 解出 `Frame_Cuts.csv` 和表内用到的 60 Hz BVH；保留风格子目录或放在同一目录均可。源文件放在工程外。许可与改编说明见 [CC BY 4.0 署名](../../licenses/100STYLE-CC-BY-4.0.txt)。

使用独立的 Python 3.14.5 环境，在工程根目录运行：

```powershell
python -m pip install numpy==2.6.0 scipy==1.18.1
python dev/import_100style.py <解压出的100STYLE目录>
```

转换器按原片的 YXZ 顺序解算骨架，去掉行进方向和跳跃抛物线。每个循环采样 32 等分，保留末端衔接帧。左、右脚的接触点分别对齐到周期的 1/4 和 3/4。静息叠加少量 Balance 的换重心，走路混合 Neutral 和 BigSteps，跑步混合 Neutral 和 Rushed。走、跑、蹲行和负重各有前进、后退、向左、向右四段独立录制。翻越用 HighKnees 的提膝和屈腿角度，手部再贴合围栏。起跳与落地共用 TwoFootJump_FR 的同一分界帧，腾空时只播放一次，落地由实际接地触发。

[骨架适配](../../scripts/style_motion.gd)按角色的腿长、髋宽和关节轴生成脚踝轨迹与膝盖朝向。[动作库](../../scripts/actor_motion.gd)只移动模型，位移和碰撞归游戏控制。持物、护理、攻击与处决保留手部接触和事件时间轴。座位由场景定位；[骑乘](../../scripts/campaign/ride_pose.gd)用 Balance、BentKnees、WideLegs 分别驱动平衡车、驾驶位和后座，再解算脚踏、转把和扶手。修改数据或骨骼映射后同步递增 `actor_motion.gd` 的 `REVISION`，旧预置居民下次入场会刷新动作。

统一验收入口：`dev/qa_100style.gd`（动作来源、脚步方向、第一视角、切换与跳跃）、`dev/qa_ground_stride.gd`（鞋底）、`dev/qa_ride_fitting.gd`（全套员工外观的三种骑姿）、`dev/qa_replay_motion.gd`（监控替身）。特殊体型和湿街角色另见 `dev/qa_juggernaut.gd`、`dev/qa_porters.gd` 和 `dev/qa_rain_guests.gd`。

## 小满披萨到东门的跑姿

使用 [100STYLE 原始 60 Hz BVH](https://zenodo.org/records/8127870)（Ian Mason，CC BY 4.0）。从 `100STYLE.zip` 取出 Neutral、CrowdAvoidance、Rushed、Angry、Followed 五种风格的 `*_FR.bvh`，保留原文件名。无需全量解包或把素材放入工程。

在独立的 Python 3.10 环境安装 `numpy==1.26.4 scipy==1.15.3`，从工程根目录运行 `python dev/cast/bake_retreat.py <动捕目录>`。输出 `assets/after_hours/escape_*.tres`。每个跑步循环采样 32 帧。脚本把触地点对到 1/4 和 3/4 周期，延长步幅，支撑期固定脚尖，腾空期按重心弧线收腿；回摆时手腕避开外套。[骨架适配](../../scripts/campaign/retreat_take.gd)用实际腿长换算每个人的步幅，按走过的距离推进动作和落脚声。

[街口居民](../../scripts/campaign/east_retreat.gd)由主机分两拨移动：前 12 人从店门跑过，后 6 人在镜头切走后跟上。[镜头内的 42 名群演](../../scripts/campaign/east_arrivals.gd)按弧长采样，在低机位用已出画的 14 人换装补进远处，切到东门时重新排位，不进入存档、寻路或门锁判定。统一验收用 `dev/qa_last_supper.gd` 看三处人流和过窗速度，`dev/qa_east_gate.gd` 查居民过门时与推车的距离。

### 重建街口群演

改动 `east_arrivals.gd` 中的选角、身高或动作，或更新相关的骨架、人物网格、跑姿、[动作适配](../../scripts/campaign/retreat_take.gd)或[远景网格](distance_suit.gd)后，在导入完毕的工程里运行：

```powershell
& $godot --headless --path . --script res://dev/bake_east_doubles.gd
```

`assets/after_hours/doubles/` 中的 42 个场景随 Git LFS 提交。每人只保留该镜头所用的一条跑姿，沿用原角色的步幅、衣物及配件。脸部使用共享图集和原顶点属性，发束保留根、梢和转弯处。行进路线、起跑相位、后排换装和回望仍由分镜驱动。居民、玩家与近景演员继续使用原始网格。

集中验收时，在隔离目录对照原演员的步幅、四个动作相位和轮廓：

```powershell
$env:FLOOR_PROTOCOL_QA_DIR = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid()))).FullName
& $godot --path . --script res://dev/qa_east_doubles.gd -- --photos
```

逐组比较 `runners-*-cast.webp` 与 `runners-*-street.webp`，再用上面的聚餐流程检查实际人流。

## 标定与数据

- [fits.json](fits.json) 的键是原文件名去掉 `Character_` 的部分。`ring` 记录原网格一侧从前到后的颈圈高度。`shape` 依次是头宽、头高缩放，下颌、面颊、鼻梁偏移，眼睑开度比例，颈部半径和眼高。站姿空间以毫米计，+Y 向上、+Z 朝前。
- `tailor` 选择面部图集：0–5 用 plates_0，6–21 用 plates_1，从 22 起每 20 人依次用 plates_4、5、6。`landmarks` 为眼中点 x、y，半瞳距，鼻底 y、唇缝 y，均为整张图上的像素。`panel` 默认与 `tailor` 相同，服装分别用 plates_2、3、7，−1 保留原衣料。图集以带 mipmap 的 Godot 纹理保存。
- [bind.gd](bind.gd) 读取各自骨架的静止姿态，调用 [build.py](build.py) 拟合后还原到原蒙皮空间。保留 `portrait` 表面的 `CUSTOM0`（眼睑和嘴唇）、头骨局部坐标的 `lip_socket`（进食和说话）和 `garment` 表面的蒙皮（手部定位）。换衣服只改材质。
- [anatomy.npz](anatomy.npz) 已包含两套中性头颈和手部输入。只有更换基网格时才需重新提取：[素材来源](../../ASSET_CREDITS.md#近景人物--assetscast_detail)。解压 1.4.1 素材包，使用 Blender 4.5.9 执行 `blender.exe -b --factory-startup --disable-autoexec --python-exit-code 1 -P dev/cast/extract.py -- 路径/human_base_meshes_bundle.blend`。轮廓索引和腕部切面依赖该版本的拓扑。
