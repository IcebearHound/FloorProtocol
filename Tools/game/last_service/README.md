# 末班接应：场景与实体

玩家直接用 `Build/floor-protocol/assets/last_service/` 中的 GLB 与图集。Godot 负责导入、实时光影和动作；运行和发行不需要 Blender、旧版工程或外部素材目录。

## 修改模型

制作工具固定为 **Blender 4.5.9 LTS** 的 Python 环境（使用随附的 mathutils 和 NumPy）。从 Blender 官方发行归档的 Blender4.5 目录取 `blender-4.5.9-windows-x64.zip`，解压到仓库根目录下的 `Build/tools/`，保留版本目录。用仓库根目录作为工作目录，例如只重做病区和倒挂乘客：

```powershell
$blender = '.\Build\tools\blender-4.5.9-windows-x64\blender.exe'
& $blender -b --factory-startup --disable-autoexec -t 5 --python-exit-code 1 -P .\Tools\game\last_service\mill.py -- patients infirmary
```

`--` 后可写模块名或一个或多个 GLB 的文件名（不带扩展名），留空会重做整套模型。每次运行会从 `shop.FINISH` 写出 `scripts/campaign/night_stock.gd`，并为新资源创建导入设置；已有 UID 保留。新增模型须和对应导入设置、所用图集、制作源文件一起入库。GLB 走 Git LFS。

| 制作模块 | 模型与枢轴 |
| --- | --- |
| patients、procession | 病患与推床、倒挂乘客、婚服和单独揭开的盖头、灯笼 |
| boiler、fittings | 连续鱼身与鳃齿、炉眼、手轮和固定阀座、压力表与灯具 |
| island、infirmary | 车身截段、开合门、站牌和两种灯形、病区隔帘及阅片灯箱 |
| stockroom、concourse | 搬运工、行李牌、输送带、档案柜、铸声厂、出口 |
| reception | 接应厅、安全闸、回执机、压印头、隔离门和晨光帐篷 |
| inspector、relay | 剪票员制服、独立面模和双臂，返程车的透窗门、隧道侧壁和双侧隔离闸 |
| crossing | 双线路基、曲面隧道、信号机和有齿的列检车，车头原点与碰撞前缘重合 |
| darkroom | 冲洗槽、晾片架、放大机、光圈、底片人和受击时裂开的相纸 |
| span | 五种悬桥、滑轨、带观察缝的车厢、露天返程站、环廊车列、双臂闸和地面导标 |
| apparitions | 病区巨像和推床、铸钟、行李漩涡和压印头、列车的乘客和咬合器、相机和叶片 |
| undertow | 悬链和巨手、花轿和宾客、闸外巨兽和鱼群 |

只重制八站扩建部分，在同一制作命令末尾使用 `-- span apparitions undertow`。只改车钩和乘客时用 `-- gantlet manifest`。原图、材质、机关时钟与统一验收视角见[异常站制作说明](station_visions.md)。

## 定位、材质与动作

- 以米为单位，Y 向上，玩家向 -Z 前进。站牌名称及灯数来自 `night_junction.gd`。车道、阀门和掩体沿用 `night_trial.gd` 的坐标。两种行李架的水平占地归一为 1×1，放置时直接按同一份碰撞矩形缩放。
- `shop.py` 在局部坐标制作曲面并将接触遮蔽烘进顶点色；`mill.py` 按材质合并零件。每个 GLB 的 `LS_材质名` 节点是运行时换材质的接口。保留名称、UV、顶点颜色和原点，不合并独立运动的门扇、手轮、印章等枢轴。
- `night_cast.gd` 在每个可见房间内共享材质，`night_salt.gdshader` 用同一个时间参数驱动一条鱼的皮、鳃、牙齿和鳍。站台外侧的水窗与沉车内的水面共用 `black_tide`。水面按车厢的 4 米节距和两排灯管的位置计算反光；鱼头位置与水波使用同一套车厢坐标。观战也不读取屏幕或深度贴图。
- 常规场景和分岔救援分别装配在 `night_scenery.gd` 与 `night_return.gd`，动态反馈在 `night_stage.gd`，回执和接应门的镜头在 `night_cut.gd`。联机与过场的时机由原有旅客状态控制，模型不发放到站资格。
- 病区床头、门号、站名、设备铭牌及接应闸使用 `night_print.gd` 选择 ImageGen 成品牌面，复用 SAFE-07 的搪瓷印刷材质和数字图集。图集在 `assets/safe07/printing/metro/`，行距以实际接缝为准。站名按同一套正式站名和近似站名成对排印，指示灯仍是独立模型，数量和形状直接取自本局车票。

## 返程与分站

- 开门后的抓握、退回站台和目击者看到的拖行用同一个抓人时钟。返程列车的车窗可以看到真实侧壁，指示牌从 `metro/sidings` 取图，按分派到的错站选择整块牌面。
- 错轨隧道的轨道中心从 X = ±1.614 米外移到 ±2.42 米。模型朝 +Z，车身从车头向 -Z 延伸约 6.34 米，返向一列由场景转向。暗房的 `halo` 以 1 米为半径，运行时按 `Trial.LIT_RADIUS` 等比缩放。车头和底片各有独立受击近景，另外六处沿用 `contact.glb`。
- `dev/qa_night_views.gd` 的 `seized`、`pulled-away`、`moving-back`、`siding`、`latch` 和 `latch-lifting` 对应抓握、目击、行车、停车和开闸。`dev/qa_night_relay.gd` 走真实双人输入，含错站内放弃、观战、赶往同一站做复活任务和两侧交接。统一验收时合并看这两个入口。

## 地下设施模型（HY-07）

**从 [四层施工图与制作命令](atrium/README.md) 开始。** 地下入口是 `res://scenes/floor_07.tscn`。在 `Areas` 里打开一整层，不再把平面房间搬到不同高度。地面安置站单独装配。改墙、门和家具碰撞时从 `atrium/survey.json` 及对应制作配方重制楼层，避免脱离碰撞面单改步行图。新模型使用米制坐标，Y 向上、+Z 朝向使用人。

以下是保留的独立小件及印刷底版的制作环境，不需要用它们重建楼层。使用 python.org 的 64 位 CPython 3.14.5 和 Pillow 12.3.0。字形来自工程已有的 Noto Sans CJK 与 Oswald，不读取本机系统字体。以下命令在仓库根目录执行；只改几何时可跳过排印。

```powershell
py -3.14 -m pip install Pillow==12.3.0
py -3.14 .\Tools\game\last_service\check_print.py
py -3.14 .\Tools\game\last_service\service_marks.py
py -3.14 .\Tools\game\last_service\carbon_roll.py
$blender = '.\Build\tools\blender-4.5.9-windows-x64\blender.exe'
& $blender -b --factory-startup --disable-autoexec -t 5 --python-exit-code 1 -P .\Tools\game\last_service\mill.py -- checkpoint observation reprography stairwell induction risers
```

房间及方向标识使用 ImageGen 成品版面，见 `assets/last_service/atrium_*.png`。门楣、柜台、磨砂隔断和设备标牌依实物裁边；索引和 UV 在 `atrium/plates.py`。改门向时先核对两面箭头，再看单向规则与图上的门符号。交接匣、挂轮、表针各有独立原点，不要把可动部件焊进静态壳。

疏散图从 `Index` 读取房号、空间范围和实景图签，从 `Bodies` 读取隔墙、玻璃和大件，从 `Doors` 读取门况。总览按楼层并排，跨层路线按梯段分开。B4 不出现在公开图纸上。通信中断时不画一条横穿房间的直线。`printing/annex.png` 和 `map_key.png` 保留给楼层键和图例。

现场动态插片还使用 `safe07_print.gd` 和 `safe07_signs.gd`。保留工程中的 `printing/`、`check_*` 原图及小件；更换图版时同步检查裁切、印刷字向与灯光。

### 竖向剖面与留置底联

- A、W 是 B1–B3 两座独立双跑楼梯。C、D、E 连接 B2 与 B3，西干管检修终点的 07-乙只在异常开启后通往 B4。每跑 12 级，踏面 290 mm、踢面 175 mm。连续坡面负责角色胶囊。F1 在同一井道停靠 B1–B3，通行与乘员由房主确认，不作为追兵的寻路捷径。
- `section_grade.gd` 负责标高、楼梯局部坐标和每层独立的格点编号；`section_paths.gd` 从各层的 steps 和 crossings 装配有向步行图。`section_relocation.gd` 将旧定位迁到可站立的接点，不新增旧档原本没有的任务。不要给 B4、延伸通道和电话交换室增加公共路径。
- 统一验收入口：`dev/qa_safe07_facility.gd` 已包含 `qa_safe07_section.gd`，共同检查营业区目标射线、逐级踏面、F1 三站、复测、检修板、底联分支与原路返回。主线与维护线分别用 `dev/qa_front_walk.gd`、`dev/qa_facility_walk.gd`，导视用 `dev/qa_evacuation_desk.gd`，光照用 `dev/qa_ward_night.gd`。

### 连续延伸：只换远景，不挪玩家

- A、W 两梯以双跑为一层循环，B4 沉降梯按一跑一平台延伸，退号廊按三窗一组铺开，留置廊按每扇玻璃续接。向前、后退和回头都走实体坡面或地板，原地等不会把人送回去。解开机关时，远处的人仍可循原路回来，进入与原建筑重合的安全段才接回公共区域。
- `safe07_walk.gd` 定义带方向的跨号、标高和归路；`safe07_extension.gd` 组装墙体、平台和连续碰撞；`safe07_spans.gd` 保留每个玩家周围的路段，回收无人占用的远段。存档按成员记住所在路径，不重播旧位置指令。独立的电话交换室仍按第五个直角换向。
- `safe07_current.gdshader` 按世界距离串联灯带。蓝光跟着水流沿梯井上行；退号单在顶棚回卷，印机跟着灯波逐窗落槌；沉降梯外缘跑琥珀光，内圈只认脚步；留置窗外的办公室依次上下倒置。复位时灯波向机关收拢，不遮镜头。统一验收除下列机位外，沿 `return_run` 看整排窗口和纸流，移动中确认远景续接处没有闪烁、透底或撞墙。

### 双人交接 / 统一验收

- 按《回线开发版》“双人乘梯”启动两个进程，只给房主的 `--transfer-host` 追加 `--section`；另加 `--counterfoil` 可覆盖上下两端的旧案实物及双人落印。跳闸后关闭自动遭遇，等引导结束，再把两人放到主梯入口。每处只在入场时定位，其余走位、视线和长按均由两端各自操作。
- 乙实走下行，在中间平台绕过玻璃再走十二级，自己上楼回到手轮旁。两端确认视角、走速、台阶上的水流方向和阀位，途中不应收到位置修正。只有乙抬头读检修图，甲也能翻到原件。甲按可见的气泡止水，写一次临时滚动存档，检查解码后保留规程与阀位且没有旧的折返指令；乙按空管开阀，两端都解锁。这里不重启客户端，断线接管另看“中间平台”。
- 两人实走越过第三窗，按乙、甲、乙的顺序各站一枚足印，检查双方看到的联次和归路、止挡及人物位置是否连续。乙回到 B1 西端 04 窗抽纸，甲应同时拿到 04 窗的时间凭据。再到 B3 电话交换室。甲抄 01、02、03，乙从反向走到 04，来回跨一次直角接缝，再到 05 按四次回铃键。甲乙应回到同一座四边形，甲的交接记录里同时出现 B1 的存根和 B3 的转接单。两端结果沿用 `v6-door-network-host.json` 和 `v6-door-network-client.json`。

### 现场规程 / 原件回看

- 四张规程与 `check_notices.png` 的四个版面一一对应，第五张回铃规程另用 `check_ringing.png`。房主按实物坐标判断距离、正面视线和遮挡。连续看清 0.38 秒才收录，同班人共享。规程只供回看，不作为开锁条件；读档只保留已经看完的原件。
- 主线手机「记录与核验」保留发现时的现场照片。进入循环后初次打开记录，优先展开已读的对应规程，Q 对照现场，F 看原件。独立夜班没有手机，改在 R 交接台翻「现场留底」；未留底时维持三页，不展示将来会遇到哪些材料。
- 统一验收：设施用例中的 `clip` 检查六处观察点、隐藏层封闭时禁止收录、中断后重新计时、与实物一致的裁切、手机对照及读档。独立夜班的 `qa_shift_log.gd` 检查新页首次出现、键盘 / 鼠标 / 手柄翻页和两行原件，画面对照 `source`、`carbons-pad`。

### 竣工剖面图 / B1 来访前厅

- 剖面图装在正门电梯东侧的南墙，从来访前厅朝南看。以实景 `Details/junction_chart` 为准；读图点、遮挡与灯车都跟随这块玻璃橱窗。
- 原件与回程复拍为两张 ImageGen 底片 `check_asbuilt.png`、`check_asbuilt_recall.png`。`check_sink.gdshader` 按两版剖面的三条楼板线套准。灯车跟随各楼层的中心线移动；图版或裁边有变，需一起核对 `safe07_cutaway.gd` 中的灯位。用 `mill.py -- check_cutaway check_carrier` 重制玻璃橱、双面吊牌和灯车。
- 先近看原图，回程再看。代签后第四层的灯常亮；抽回时图纸会在五秒后复原。错过第一次无妨，回来仍可以读原图再复拍。不覆盖旧图，不在疏散图上增加楼层，也不作为通关条件。
- 统一验收：`qa_safe07_section.gd` 的 `wall_case` 覆盖代签和抽回的前后画面、半途恢复、指示灯与手机双向对照。`qa_shift_log.gd` 的 `carbons-pad` 覆盖两排共十二张原件。联机补看两名玩家各在一层时的灯位，应能从大厅判断同伴所在地，不能在复拍前看到隐藏层。

### 回程复秤 / C–D 出闸

- 外闸每扇门的内外两侧共用同一对字轮。`check_headcount.png` 为 ImageGen 的蓝、黄两块搪瓷牌和 0–9 字模；`mill.py -- check_headbook check_headscale` 重制底座与转鼓，`check_odometer.gdshader` 驱动。
- 普通入闸两表一致。B4 处理底联后，首次平静时由 C 进 D 出，背靠 C 看两扇门。代签时登记先加一，拍窗后实测跟上；人走光后两表仍在 01，留下一只手。抽回时只有实测多算，手印沿窗滑落，实测倒拨，空闸回到 00；剪断交班线后不再有多出来的掌印。追猎、撤离等紧急情况不延长均压。额外的人不参与防夹或通行判定。
- 统一验收：设施用例的 `return_weighing` 接在双向通行之后，覆盖回程选择、错位读数、均压中恢复、迟到的拍窗、开门与空闸。联机可让甲进闸、乙在外面观察，内外表数一致，双方都能在手机上对照底联与回程记录。

### 中间平台 / 回水

- A 与 W 共一组联锁。下行途中倒灌只选一处，两端都能继续走，解锁仍需沿原路回到手轮平台；上行、看监控、重走和等待均不解除。按检修纸上的管位特征关倒灌、开空管，三根齐平才复位。手轮按一次只动作一回，错序弹回。第一股洪水从下段梯脚冲上来，后浪追过平台，转弯时在外侧堆高。关阀后浪头平息，台阶仍被淹没；复位后水才顺阶往下退。白沫随浪走，指示气泡只在倒灌的玻璃管里。用 `check_notices.png` 左上图，管位由当班种子分配。
- `safe07_watercourse.gd` 按 `atrium/rises.py` 的踏步和转角生成水底轮廓。两岸落在踏步上，深水区用 `UV2` 展开踏鼻上方的水面。`safe07_backflow.gd` 的基准水深为 28.5 cm，首浪额外抬升 41.5 cm；`safe07_runoff.gdshader` 根据涡流和转角调整浪高，最高处低于 80 cm。改梯段尺寸时核对转角、接缝、栏杆浸水线和手轮净空。
- 房主保存阀位、误操作、复位记录，重连不保留旧操作者。`qa_safe07_section.gd` 的 `continuations` 检查两个方向的重复、实物手轮射线、错序、半程恢复和解锁后的通路。对照 W 梯同一低机位的 `west_break`（0.46 秒）和 `west_surge`（0.97 秒），浪头应从梯脚逼近镜头，淹过下层横杆，白沫贴水。看 `a_uphill`、`a_bend` 的贴阶水流和平台转弯，`valve_air` 的液面与逆行气泡。对照同机位的 `west_rise`、`west_held`、`west_drain`，确认上涌、止水、退水三个阶段。两条实际步行用例在遇到联锁时从现场读取气泡和空管，按 E 转轮后再接原路线。多人统一验收时补查：甲在左侧操作后下线，乙从对侧完成操作；在环内全部人员的行走、伏低、监控和脚步仍可用。

### B1 交档厅 / 退号复核

- 交档厅从东向西经过 01–04 窗。靠近 04 时，柜台和整段灯轨往两边延伸，每隔 6 m 一窗。看脚印和玻璃下沿的章，按 03 → 02 → 01 面向窗口站定。脚底擦过印台不算；错序退白，可直接重试。已盖的号不受第二个人重复站位影响。三联齐后沿灯带回到 04 窗黄铜线内，再取存根。
- `atrium/hall.py` 和 `atrium/recurrence.py` 负责实景与延伸段，`safe07_refund.gd` 控制发号和盖章。原画 `check_return_signs.png` 为 ImageGen 八块发光牌，退号须知用 `check_notices.png` 右上图。正式验收由 `qa_safe07_section.gd` 的 `wickets` 跨越两端、反向试站、错序、恢复及检查末端墙。联机补查：一人中途加入，另一人盖完章；确认远端仍有支撑、原位可转身，两人能分别走回同一条现实通道。观察 `return_counter` 和 `return_terminal` 两个机位。
- 第四声落章后，04 窗的滚轮送出 `check_carbonstub.png` 这张 ImageGen 存根。抽到一半松手，纸会回弹；长按抽到底，23:17 签收、23:29 到场的原联归档。玻璃后面那联留在与目击者等高的位置，横移能看到它跟过来。机位：`return_slip`、`return_double`。
- 退号本身即可原路离开。**取纸**才算到场时间凭据，与内线、冷柜三选一；不代做检修，不抵 B3 标高。用 `qa_safe07_section.gd` 的 `fourth` 检查出纸前后射线、打断重取、一次归档与读档。手机「记录与核验」可用 F 放大原件，当班见过夜餐券的可用 Q 对照 S-07。未读调令前不要显示人事档案。

### B3 电话交换室 / 第五个直角

- 从 B3 电话交换室北面入口向南，进入 01 分机。图纸上只有四边。贴着玻璃绕行，过 04 仍是另一面玻璃，红牌 05 总机。顺、逆走均是五个直角一圈，等待或绕行不会开门。
- 各分机可站定听一声来电，或者看铜铃下的发光片。抄好的记号属于同班，按号码排列。对应关系看右侧的规程。到第五窗分别瞄准短铃、长铃按键，按住 E，松开，再按下一枚。误发四声后原记录不丢，只清空回铃。接对后耳机会升起来，转向玻璃；四面重新闭合，01 窗对面恢复出口。余留物件归到 01 窗前，档案袋在入口外领回。
- 转接单和 04 窗存根都是 23:17，手机可按 Q 对照。回铃、泵组泄压、封存目录是三种独立的标高凭据；取得原件不代做旁路检修。
- 用 `mill.py -- switchroom` 制作机柜、压键、电话、玻璃、工位与耳机。图像为 ImageGen 原画 `check_exchange.png`、`check_ringing.png` 和 `check_patchlog.png`。按下文配乐的 CPython 和 NumPy 环境执行 `py -3.14 Tools/game/last_service/armature.py` 可重制两种电铃单声道声效。环廊用留置段，回铃时压低伴奏，回到 01 时切回候检段。
- 统一验收：`qa_safe07_section.gd` 的 `switchboard` 检查墙洞、整条走道、双向缝合、未观察与错号、双键射线、半程恢复、转接单配对与物品回收。`qa_safe07_facility.gd` 机位 `phone_entry`、`phone_one`、`phone_five`、`phone_voucher`。双机用同一协议（连续延伸自 128 起，当前值见 `scripts/game.gd`），按上面的 `--section` 合并走一次。

### 末端沉降梯 / 水准闭合

- 07-乙 开启后，从 B4 水准前廊向西可到沉降观测梯，不需要动用签收台的印章。踏面 290 mm，12 级一跑，平台 2.80 m。新平台每次减 2.10 m，层牌却不动。上行也计一次。退回上个接点前、面向上层，完整倒退下一跑。扶手下的亮条按真实水平位移一节一节接通，转身、跳过、退回原位都要重来；沿途可停。成功后从所在平台走回第一跑；封板只隔开公共区域，不在仍有人行走的路线上落下。
- 用 `mill.py -- sounding` 加工台阶袖套、观测表和封板。沉降观测及基准点用 ImageGen 底片 `check_survey.png`，仪表读数为独立七段管。正式验收 `staff_walk` 覆盖两个方向、途中读档、停留及第 11 / 12 级边界；查看 `staff`、`depth`。多人在不同平台时，一人走完全程，其他人保持所在平台和朝向，各自走回第一跑，进度不能拼接。

### 留置室 / 停电复核

- 五扇冲印窗两端继续接出门框和玻璃，走远后按提示回到有铜键的五扇窗。照明总闸有两处手柄，动作联动，拉下后显影。人侧移或蹲下，一道影子会跟，另一道不会。按重影所在窗的铜键；错按只弹回，不换窗序，灯路也不会自行接通。清掉重影，才到原件签收台。老班次如果已到签收台，不要在回程再把人拦下。
- 用 `mill.py -- fluoroscope` 制作柜体与弹键。ImageGen 透光原片 `check_photogram.png` 由 `check_exposure.gdshader` 投影到每片玻璃背面；同一张底片用两个偏移量曝光。复核标识在 `check_survey.png`，规程在 `check_notices.png` 的右下角。旧灯罩只改留置室这几盏灯的局部材质，其他楼层照常工作。
- 统一验收：`projections` 从两端反复穿越，逐个验证七处触点的射线、断电、错窗、重载和复位。请另看 `breaker`、`shadow`、`extra_shadow` 机位并双人交接：甲拉闸后离线，乙能在电池耗尽的情况下读完底片、注销并继续签收。

### 配乐《第二张底联》

Sound 原创无声乐录音，105 秒。工程直接使用三段 Ogg Vorbis 循环，不需要母带或合成服务。母带在制作者本地保留，不随游戏分发。候检、落差和留置三段由同一段录音交叉剪接，切换与监听衰减分别由 `seventh_echo.gd` 和 `sound.gd` 原有双播放器控制。音乐总线在菜单、静音、语音及终端监听时沿用原设置。

如要从原始 WAV 重剪：python.org 64 位 CPython 3.14.5，`py -3.14 -m pip install numpy==2.5.3 imageio-ffmpeg==0.6.0`（Windows x64 自带 FFmpeg 7.1），然后 `py -3.14 Tools/game/last_service/countertone.py <原始双声道_48k_PCM16.wav>` 。统一验收时，`dev/qa_sound_palette.gd` 的现有 Music 总线采样用例也涵盖三条循环末端。

### 两张床头卡

- `atrium/medical.py` 与 `mill.py -- clinical` 分别布置和加工两间隔离病房与冷链室的床、滑帘、被单、设备带和留样柜。保留原床体、冰柜的碰撞及独立校准面板。ImageGen 的 `check_units.png` 用于床号、呼叫和柜头，`check_patient.png` 是床尾夹内的空床卡、留观登记与交接单。
- 先看一张空床，待两帘开合后确认被面起伏。两室都无人看时，邻室响铃，原床的脉搏消失；两张卡却都已签入。状态由主机记录，床单、监护与音响由同一时钟定位。
- 统一验收入口 `qa_safe07_section.gd: bed_check`；查看 `vacant`、`curtain`、`occupied`、`chiller` 机位。联机让乙透过护士站玻璃盯住床，甲转身时不应换床；读档后两张卡和有呼吸的一侧要一致。

### 进水与泄压

- `atrium/plant.py` 和 `indication.py` 负责机组、护网、阀组、视流器及表轴。01 进水泵等设备名与工位编号为 ImageGen 原版面，按 `plates.py` 裁切。负压机组、风机、旁路和电气仪表的动态接口见[楼层制作说明](atrium/README.md)。
- 关闭进水，水珠朝上落，天花板的积水映出楼上的入闸队列。泄压后湿痕从上往下退去。程序只保存关阀、开阀时刻，不传输水滴。倒影使用 `atrium_inverted03.png`，不需要实时复制视口。
- 泵房逆雨和检修管内的水柱共用 `safe07_water.gd` 与 `check_rain.gdshader`，从不透明场景取折射，水面由 `check_inversion.gdshader` 处理。四处主落点共用 `check_flow.gdshaderinc` 的轨迹计算，泄压后按各自的触地时间起波。
- 验收 `qa_safe07_section.gd: pressure_check`，以及 `machine`、`standby`、`rain`、`pool` 机位。核对进水、泄压两个手轮仍能从走道操作，泄压中存档并重进时不要重放水声。

### 调卷区的第四架

- `mill.py -- filestore` 制作手摇密集架、端头卷门、轨道、内间和备件货架。`check_folio.png` 是 ImageGen 绘制的号牌、十六种卷脊与盖印单据。`check_municipal.png` 印在观察井、来访、底片交接和复核等实体标牌上；裁切点在 `observation.py`；收据及表格仍沿用原印刷表单。
- B1 密集档案库从过道正面观察一架，六个手轮联动，柜号一齐变为 04。打开的号牌后有按 0.134 比例装配的实体候诊室和影像复核窗。等里面的访客走到窗前、所有人移开视线，交接单才会盖印。
- 统一验收：`miniature` 与 `aisle`、`inventory` 机位，补查中途读档、两人从不同角度看同一小室、号码回落与盖印。不同玩家看到的服装取本地形象，开启的柜号与封卷时刻由主机确定。

### 职工休息室 · 1988 年的晚报

- `atrium/administration.py` 负责休息室的布置。显像管使用 `atrium_empty03.jpg` 与 `atrium_reader03.png` 两帧，在屏内合成看报人，不占用安保终端的实景视口。
- `check_supper.png`、`check_personnel.png` 是 ImageGen 的两张原稿。晚报两面分属两张稿，前者右下是三张券。餐桌上用第一张，报纸里掉出的是最后一张。
- 统一验收入口：`evening_edition`，对照 `tea_service`、`tv_reader` 和 `evening` 机位。看过显像管再转向沙发，左页要能读到三层竣工报道。联机最后一人移开视线再放下晚报；没有人看过正文时不应自行结算。

### 值班内线与人事科

- `mill.py -- personnel` 制作安保屏框、钢木桌椅、话务台、考勤钟、针式打印机与打字机。安保终端把 600 × 400 的画面装在 481 × 330 mm 的屏框内。货架旧纸箱已被实物整架替换，号码轨贴在新层板的外缘。
- 内线接通时，连续纸从电话旁的打印机伸出，穿过人事科门口，再卷进打字机下面的槽。只有到另一头看过调令，才在档案里写入姓名。照明、滚筒、进纸和出卡共用同一时刻；纸沿 `safe07_correspondence.gd` 的 ROLL 曲线贴着桌沿与地面过门，不新增阻挡。
- 原始图版：`check_timecards.png`（钟面、考勤卡、交班告示、机牌）和 `check_personnel.png`（晚报背面、人事档案、分机表、值班须知）。统一验收：`correspondence`、`office_switchboard`、`form`、`timeclock`、`personnel`；对照 `qa_route_finish.gd` 的安保屏和库架，另查内线上一次存档、出卡后存档，以及联机两端不同视点。

### 总务科周转箱与 B-07 寄存

- 沿用上面的 Blender 命令，选用 `mill.py -- dispatch`。三种箱体共用包角、转轴、六格底托、双连杆搭扣和一张沿箱缝分成两段的封签。箱盖导出原点是轴销；搭扣和钢丝圈分别绕自身轴销转动。B-07 另带升降托盘和滑锁，屏幕仍用寄存人的实时机位。
- ImageGen 原稿：`check_issue.png` 的物资号按 00、01、02、03、04、05、07、08 排列。06 和 09 保留保险丝取用架。`check_pledge.png` 分区为开箱记录、机牌、封签和搬运标志；`check_lacquer.png` 上半为浅色烤漆，下半为织物。B-07 箱牌、存根和出楼档案使用同一张 `safe07/printing/records/custody.png`。
- 统一验收入口：`scripts/upgrade_qa.gd` 检查八个锚点、半程松手、开盖、取空及放回；`dev/qa_facility_dispatch.gd --inspect` 核对滑锁、监视器、托盘、双向交接与读档。联机两端同时看一只箱，检查一边取走的物资在另一边消失，已开箱重连不重放搭扣声。

### 隔门听脚步

- 重制音效：在仓库根目录用前述 CPython 3.14.5、NumPy 2.5.3 执行 `py -3.14 Tools/game/last_service/heels.py`。输入为同目录的 `sole_cuts.wav`（两组 Sound 拟音剪成七组，每组四次独立动作）、工程既有四种 `water_*.wav` 水花和 `handset.wav.import` 的参数模板。运行游戏只读取 `assets/audio/footfalls/` 内的成品和已有地面声。
- 制服巡员在靴底着地时发声。普通局和前五天的追兵按位移计步；看得见的鞋跟随步行动画落地，镜外继续按步幅走。脚下材质和鞋声共用一个声源，一次落脚只发一个听觉提示。每名玩家按自己与落脚点之间的遮挡听到直达声或门后的闷响。借脸者沿用同事的脚步，近身暴露由原有攻击提示负责。
- 统一验收入口：`dev/qa_sound_palette.gd`（`--audio-qa`）核对声源、遮挡、复用、站定、切层、凝视和第二声铃；`dev/qa_porters.gd` 核对落脚与柜前检查。再按 `dev/qa_enemy_room.gd` 和 `dev/qa_alley_escape.gd` 的场景复核急停、追赶与砸门。联机在同一扇门两侧监听，确认门开时恢复高频，转身背对追兵声源不消失，读档或暂停恢复不补播。
