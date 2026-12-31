# 七号设施 · 柜台、病区与地下机务

先从 `Build/floor-protocol/scenes/section/` 打开一个楼层：`b1` 面向来访者，`b2` 接诊，`b3` 运维，`b4` 只在内部复核时出现。`p` 是地面接驳安置站，不和地下室叠放。五处都使用同一套实体门、开孔、玻璃和铝窗。材质由各张图的 `section_sheet.gd` 从模型的 LS_ 材料名套用。发行工程只消费已提交的 TSCN、GLB、贴图和脚本。

## 修改格局

`survey.json` 是审图坐标（米）。朝北为 -Z，向东为 +X。地下室图纸原点在 (-42,-28)，地面站在 (-30,-21)；同一井道各层的 XZ 相同。地下地坪从 Y=0 起每次降低 4.2 米。实际标高再减 6.30 米。

| 图纸 | 空间（含通道、井道） | 门洞（含敞口与封门） | 玻璃及交接窗 |
|---|---:|---:|---:|
| B1 | 47 | 55 | 13 |
| B2 | 59 | 66 | 9 |
| B3 | 41 | 50 | 5 |
| B4 | 17 | 17 | 6 |
| P | 23 | 27 | 2 |

- `rooms`：名称、左、上、右、下、饰面类别、原图符号、用途。行号是房间 ID；不要为了排序更改它。`flows` 保留审图时的主要流线。
- `doors`：水平/竖直、中心 X/Z、洞宽、默认开向（旧存档及无人操作时使用）、构造、权限、相邻两间 ID（-1 表室外）。`glass` 中宽度之后是是否带柜台和两侧 ID。两间共边只生成一道墙。施工先扣门窗洞，再安门框与五金。
- `rises.py` 画楼梯、平台、斜坡碰撞、井道；`portals.py` 定义各自的门枢及导轨。`place.py` 的家具、目标和挂点共享同一局部坐标系。动态柜门、床头仪、回执等有独立节点；不要把有标签的模型焊进外壳。
- 房内陈设改 `hall.py`、`administration.py`、`medical.py`、`plant.py`、`proof.py` 或 `annex.py`。`plates.py` 从 ImageGen 原图逐行取 UV，水泵 P-101 / 102 用进水铭牌，P-201 / 202 用回流铭牌。改楼层时同步调整引导、权限和交互点。图纸记录在 Index，静态壳在 Fabric，家具在 Details，接触面在 Bodies，门和操纵区分列 Doors、Targets，演员和可动器件放 Mounts，光源放 Circuit。

## 重新制作

沿用[上级制作说明](../README.md)的 Blender 4.5.9 LTS。先将编辑器内希望保留的改动写回制作配方；以下命令会覆盖所选楼层的 TSCN 与对应的 GLB。只改陈设可在末尾写 `B2`；改变共用模型时用 `--dies` 重制共用件。

```powershell
$blender = '.\Build\tools\blender-4.5.9-windows-x64\blender.exe'
& $blender -b --factory-startup --disable-autoexec -t 5 --python-exit-code 1 -P .\Tools\game\last_service\atrium\carve.py -- --dies
```

`--views <目录>` 附带导出离线布景表，坐标与原图一致。模型按材料分面、按片区分块；共用模型只生成一次。建材图集象限顺序为涂料、地胶、模板混凝土、织物。原始图集位于 `assets/last_service/atrium_*.png`。提交时连同新导入设置与自动更新的 `scripts/campaign/night_stock.gd` 一并提交，GLB 按项目约定由 Git LFS 管理。

## 改动如何进入游戏

1. `floor_07.tscn` 原位装入 B1–B4。来访者在 B1 前厅西边的 07 窗办手续，A/B 与 C/D 两组气闸都可从任一端呼叫，同组两端始终互锁。B1 西边是档案交接，东边是职工区，背后为安保和内线。B2 的转运、隔离、穿戴、脱卸与洗消分别有自己的门。B3 西侧干电、东侧水务，从中段转入交换室。B4 是内部复核，不设公众导视、公共寻路或巡逻入口。
2. `egress.py` 在制作楼层时按墙体与家具的实际轮廓采样。`steps` 是半米网格，`crossings` 负责梯段连接。门洞保留双向寻路。平开门和折叠门朝远离操作人的一侧打开，关门沿原路回位；移动期间不换向。横移门沿导轨开合。统一验收看 `dev/qa_safe07_facility.gd` 和 `--door-qa`。B1–B3 回水梯与 B4 沉降梯等的重复段由 `carve.py -- --loops` 单独生成；想连同共用件一起重制，再加 `--dies`。
3. 安保底片在布景完成后单独更新。先用 `carve.py` 的 `--views` 参数将各层布景表写到工程外。沿用同一版 Blender，将脚本改成 `atrium/viewfinder.py`，参数改成 `-- <布景表目录> B1`，B2、B3 分别执行。保留 8 个 `atrium_ch*.jpg`。底片不烘焙实时人物和回灯；通道取景与动态定位同步改。
4. `section_display.gd` 按视点选择楼层、灯路和近灯阴影，发光管材质与同一回路共用强度。灯具和光源在平面上要同轴。手术车、柱、台面或门扇移动后核对接近面；命名挂点不能与其他层重复。

## 设备时钟与声音

- B2 的 6 个转子和 3 枚负压表、B3 的 10 枚水务表与视流器用 `indication.py` 的销轴原点。`section_drives.gd` 按主配电、病区负压、泵房旁路分别起停。两份原始循环 `atrium_exhaust03.wav`、`atrium_sight03.wav` 来自 Sound 原创机电音效，近场在机头与视流器播放，随隔墙、距离和所在层衰减；不写入存档。
- ImageGen 的 `atrium_extract03.png` 是 8 块设备牌，`atrium_draft03.png` 是 4 种空盘，`atrium_feeders03.png` 对应配电盘左侧上、下两路进线电压和右侧母线电压、负载电流。只裁 UV，不把指针烘进印刷层。断路器未合上时，进线可带电，母线和负载表仍应归零。
- 统一验收：分别比较断电、单筒、两筒、通电及两路继电器投入；听同层近场、隔门、楼上和离开后声音。查看 `qa_safe07_facility.gd: machinery` 以及 `dev/qa_circuit_relay.gd` 的双端装筒。
