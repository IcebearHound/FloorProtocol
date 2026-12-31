# 槐荫社区医院 · B01

从北街正门进，左手挂号，右手取药。送箱子看右边棕色的「收货处」，打电话去挂号窗口旁找蓝白色「院内电话」。两个操作点相距 8.64 m；西药房取药窗口与收货处相距 4.98 m。任务每次只启用当前一步的交互区，西药房沿用社区柜台的营业规则。

| 楼层 | 动线与房间 |
| --- | --- |
| 1F 门急诊 | 101、102 全科在同一条走廊两侧，103 换药和处置绕到楼梯后。另一翼有 104 抢救、06 床留观和 105 输液。配液室有传递窗，回收污洗另走一侧。关上隔离门后从药房旁的侧门回大厅。 |
| 2F 医技 · 保健 | 出梯正对 204 建档窗口，照片和粉色留言就在窗台的托盘上。横向候诊厅一头是 201 中医和 202 针灸，另一头是 203 妇幼、母婴室和儿童候诊。楼梯后两翼分别通向 205 采血和 206 检验、207 超声和 208 心电图。 |
| 3F 住院部 · 康复病区 | 出梯面向护士站，右前方 11—12 床，左前方 13—15 床，左后方 16—18 床，右后方康复训练室。三间病室各有卫生间，家属等候区另设公厕。红椅旁是病房电话，护士站后是治疗室，楼梯后是值班室。 |

### 一楼三窗，二楼两席

| 站位 | 工作人员和操作 | 服务时间 |
| --- | --- | --- |
| 一楼左侧 01 挂号分诊 | 接诊护士，E 问全科、检查、缴费取药动线。 | 门诊时分诊，其他时间留人值班问路。 |
| 一楼左侧 02 缴费查询 | 收费员小陶，E 核当前玩家零钱（含分）和西药房实价，不收款。 | 门诊时段 |
| 一楼右侧 03 西药房取药 | 药师陈姐，E 开原药柜，Q 保留腕带线索，也能问去哪儿核价。 | 仍按社区药房规则营业，不跟随门诊午休或傍晚关窗。 |
| 二楼 205 左席 04 采血问询 | 采血员小孟，E 分流到采血、检验、B 超和心电图。 | 门诊时段 |
| 二楼 205 右席 05 检验问询 | 检验员小杜，E 区分 206 检验、204 建档及下楼取药。 | 门诊时段 |

门诊按院内时间 08:00–12:00、14:00–17:00（不含结束时刻），且社区仍营业。五日主线第五日起，除 01 值班外停办。卷闸、暂停牌、交互区与问询员按同一班次切换。问询只在本机显示，跨窗不写交易或发物。第三天《多敲一下》可在任一开放窗口问林护士的事，按当前任务指路；一楼收货处、院内电话、二楼 204 和三楼病房电话仍由原剧情驱动。

### 顺着地贴走

- 正门两侧先分挂号收费和西药房。绿线尽头按脚印分成 01 挂号分诊、02 缴费查询两队，二楼采血室前同样按 04、05 分流。地贴不占轮椅通道。蓝线绕开推车，红线沿收货处外侧拐进急诊。挂号后从窗口左边进全科，沿走廊继续去注射换药。
- 二楼先分心电、B 超和采血、检验。再往前走到建档窗口，两边是妇幼保健和中医理疗。棕线在 201 门口分岔，另一头接 202。挂号、取药、采血、建档四处有黄色一米线，收货处不排队。
- 三楼找人只看床号。譬如找 14 床，出楼梯顺左前方的绿线，看到「13—15床」双面牌就进门。门旁是主管医生和责任护士，进门先看床尾牌，床头灯旁也标着同一个号码。康复训练室门口挂开放时间。
- 三张平面图按看牌人的朝向排版，红点标的是牌子的位置。地贴和图上的色带共用 `plan.py` 的 `route`，顺序对应各张原画从上往下的印件（6、4、4）。转弯点按走廊中线录入，箭头不要压到门轨或操作台下。

### 折返楼梯

从前厅面向楼梯，左边上、右边下。两段各 10 级，踏步高 160 mm，踏面进深 320 mm；半层转身处进深 2.10 m。每层梯口都在 z = −1.50 m，首层右侧封成消火栓柜，顶层左侧有防护栏。两翼的旧后门已封，不再通向楼梯底。

`plan.py` 的 `CORE` 给出梯口、转角、后墙和标高。`stairwell.py` 用两端各半个踏面平衡台阶和行走斜面的高度差，`clinic_deck.gd` 按同一剖面替换旧楼板、碰撞和护栏。`circulation.py` 只在半层接通两段梯跑。二、三楼各复用四套门框、门楣和碰撞。二楼科室名挂在门楣上，三楼床号和训练室名称缩到门旁信息牌的上沿，走廊方向用双面挑牌。

病区选择康复护理，参考[盐城 2011 年的社区卫生服务规划](https://www.yancheng.gov.cn/art/2011/2/14/art_23770_3620421.html)。分区参考卫健委的[社区卫生服务中心用房与流线图集](https://www.nhc.gov.cn/wjw/yjzj/201407/923cc1213fd84d3b9c5d53d28025e0e7/files/1733225203706_59863.pdf#page=4)和[《社区卫生服务中心服务能力评价指南（2019 年版）》](https://www.nhc.gov.cn/jws/s2908/201904/523e5775cdba451a81ab2fbc0628d9f0/files/b7daaf53fb004668b67a7f81c6ad1138.pdf#page=10)。楼层、门牌和家属来电的故事按游戏街区原址设计。原画、照片变体关系和提示词见 [IMAGEGEN.md](IMAGEGEN.md)。

## 改图与出件

成品在 `Build/floor-protocol/assets/clinic_2013/`。运行游戏不需要制图工具。改一扇门先改 `plan.py`：B01 局部米制，+Z 朝北街入口，+Y 朝上，朝向 1 表示从 +Z 往 +X 转 90°。楼层标高差 3.2 m。`retained` 是旧场景和任务已有实体的净空，不要再建第二份碰撞。

- `typeset.cjs` 用工程内的黑体、宋体和数字字体制作门牌、分区图、五幅叫号屏及三层接触阴影。排版同时把三张平面图和梯段剖面输出到临时目录的 `b01.png`，可对照现场修改。字版变化时，必须连模型与 UV 一起出件。
- `interior.py`、`fixtures.py` 和 `stairwell.py` 经 `forge.py` 调用相邻的 `last_service/shop.py` 和 `mill.py`，输出三层固定陈设、18 组共用部件及导入卡。不要改名 `LS_Amber`、`LS_Art_lineup`，剧情会操作这两个真实表面。
- `ward.py` 做推拉门、床尾牌、被服和窗帘；`recovery.py` 做平行杠、肋木架、训练床和助行器。`vinyl.py` 把字贴、圆角转弯和箭头做进三层固定模型，不挂交互或碰撞。
- `circulation.py` 在制图时沿每段导视线和训练通道每隔至多 5 cm 核对净空，并检查八个床尾。输出 `survey.tres`，含墙段、洞口、实物、灯、席位、操作点和三角面。运行时 `clinic_navigation.gd` 在街区最终网格上只替换院内部分，接回原坡道的两个点。地坪、隔墙、静态碰撞、床位和任务目标读同一张图。
- 新增共享模型后，保持其材质名与 `clinic_fit.gd` 一致。39 张 ImageGen 原画保留在资源目录，只有 `enamel.png` 和 `contact.png` 是排版生成物。不要提交临时 JSON、包缓存或 Blender 工作文件。

制图环境：Python 3.12.14（标准库）、Node.js 24.16.0、`@napi-rs/canvas` 1.2.1、Blender 4.5.9 LTS。使用工程的固定版本工具，或从 [Python](https://www.python.org/downloads/)、[Node 归档](https://nodejs.org/dist/v24.16.0/) 和 [Blender 4.5 归档](https://download.blender.org/release/Blender4.5/) 安装，将对应的 python、node、npm、blender 放在 PATH。完整取回工程字体和 Git LFS 素材后，从仓库根目录用 PowerShell 运行：

```powershell
$ink = Join-Path $env:TEMP ("b01-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $ink | Out-Null
$src = "Tools/game/clinic-art"
npm install --prefix $ink --no-package-lock --no-save "@napi-rs/canvas@1.2.1"
$env:NODE_PATH = Join-Path $ink "node_modules"
python -B "$src/plan.py" "$ink/plan.json"
node "$src/typeset.cjs" Build/floor-protocol "$ink/plan.json" $ink
blender --background --factory-startup -t 4 --python-exit-code 1 --python "$src/forge.py" -- $ink
blender --background --factory-startup -t 3 --python-exit-code 1 --python "$src/rounds.py"
```

只改工位和日用小件时，仅需最后一行。修改固定窗框、玻璃或墙上导视时，一并重制相应的楼层模型。原画与成品在 `assets/neighborhood_life/`：`windows.png`（一楼三块搪瓷牌和暂停牌）、`labs.png`（二楼两席）、`desk.png`（四块排队地贴、收费员工牌和终端界面）、`effects.png`（病历、交班、印花、街报、绘本等九格）均为本项目 ImageGen 原画。保留牌面比例、数字和图标。模型以 `plan.py` 的席位、诊桌、床头柜为基准分区烘焙，`neighborhood_life.gd` 在原楼层、住宅、信箱和商铺偏移节点下挂接，`clinic_windows.gd` 单独管理窗口行为。

工位另用两张 ImageGen 原画。`rounds.py` 按 `keybed.png` 原图的分缝为每台键盘切出 73 个独立键帽。`clinic_forms.png` 上方是检验报告，左下是采血登记，右下是西药处方。改图时保持分区和朝向，改台面或换人时一并核对 `clinic_desk_work.gd` 的指腹落点。工作副本没有交互或交易逻辑。

01/02 后台由 `rounds.py` 调用 `intake.py` 制作。机座和打印机保留在 Reception；挂号夹、票联、纸卷、走线和磨亮的包边合为 IntakeFiles，印面复用 `effects.png` 的门诊病历、交班记录和牛皮纸。三处壁挂件分别贴齐 x=−8.25、z=2.02、x=−5.40 m；后柜上的瓶盘、章和立夹仍属 TriageBench。改尺寸时同步核对 `clinic_gallery.gd` 的 `office_contacts`，用三层复拍的 `at-hospital_reception`、`near-hospital_billing`、`green-end` 和 `02-paused` 对看，避免挂件越过员工通道或卷闸挡手。

`rounds.py` 调用 `gallery.py`，将门厅吊顶、药柜收边和 205 洗手耗材、后柜分为两批。03 使用 `windows.png` 第三行，装回原吊框。`clinic_gallery.gd` 只从门厅印刷面中撤下旧药房牌，保留同批收货处；改 `Art_signs_lobby` 时需同步核对两个面的坐标。旧街区若已预装日用品，首次绑定窗口时补装这两批并更新药房，不重新布置座椅和接待台。

### 03 发药托盘

`interior.py` 仅保留石台，顶面 1.048 m。`rounds.py` 调用 `pharmacy.py` 分出常设的 RxBench 和随药房营业的 RxIssue；后者整张衬纸随药包收回。首次从旧模型更新时，除 `rounds.glb` 外也要更新 `clinic_2013/outpatient.glb`，否则老台面上的两只白盒仍在。玻璃内外的瓶贴沿用手持恢复药的 `clinic_badges.png`。两盒沿用原来的红、绿分色，`pharmacy_parcels.png` 上方为桥与院楼图案，下方为对应虚构批号；分界约在纵向 67%，勿按等高切开。

只看出药口：图形模式临时档和独立 `FLOOR_PROTOCOL_QA_DIR`，`--resolution 1600x900 --script res://dev/qa_clinic_pharmacy.gd -- --development --five-day-dev`。看 `CLINIC_PHARMACY_OK`、`clinic-pharmacy.json` 的支撑间距（毫米）和三次实景光照。对照 `at-hospital_pharmacy`、`handoff`、`lip` 的实站、印面和沿口，`forms`、`stock` 看备品架，`late` 仍可取药，`closed` 和 `empty-tray` 只留用过的托盘。

## 统一验收入口

三层材质与灯光：隔离存档和 `FLOOR_PROTOCOL_QA_DIR`，图形模式 `--resolution 1600x900 --script res://dev/qa_clinic_finish.gd -- --development --five-day-dev`。取 `CLINIC_FINISH_OK shots=17` 和 `clinic-finish.json`。从 `green-end`、`blue-start` 对照暖白候诊墙裙、木扶手和蓝边走廊，近看五窗的脸、号牌与地贴，白瓷台上仍能辨认药盒印面。对看 `open-hall` 与 `transfer-hall`、`03-open` 与 `03-closed`，再看 205 收班和三楼被服。灯表仍为 14、19、19 盏，两处反射罩分别朝挂号窗和 205 倾斜。更换色板时，三层主体、`stool.glb`、`neighborhood_life/rounds.glb` 和灯表 `survey.tres` 需同步更新，勿用旧预装场景对照新着色器。

只看问路到取药、205 入口的光学变化：隔离存档及 `FLOOR_PROTOCOL_QA_DIR`，用 `--resolution 1600x900 --script res://dev/qa_clinic_gallery.gd -- --development --five-day-dev`。看 `CLINIC_GALLERY_OK` 和 `clinic-gallery.json`；对照 `open-hall`、`turn-from-01`、`blue-line`、`03-open` 和 `03-closed`，03 只出现一组，凭单提示、药师铭牌和收货处各自清楚。再从 `205-door`、`04-05-queue` 走近看两席，检查 `205-stock` 后架落台、纸巾与洗手液不穿门，`04-05-paused` 落闸后留空。

对照 `01-02-queue` 和 `04-05-queue`：从脚印沿视线向上应能依次看到一米线、办事口、当班人员和唯一一组编号牌。近看 01 左侧仍可取社区物资，02 在岗人员为蓝色套装，04、05 无护栏横跨窗台。再看 `home-sofa` 的沙发扶手与搭巾。

只复看五岗时，在下方窗口入口的用户参数末尾加 `--clinic-windows-only`。看 `02-contact-left/right` 的双手交替触键及腕托、`04-register` 的右手指行，和 `work` 下对应帧的 `gap`（蒙皮指腹相对印刷面的垂直距离，米；正为悬空，负为穿入）。对比 `03-form`、`near-hospital_pharmacy`、`03-wrong-window` 的脸和处方上沿，以及 `04-05-work-a/b`、`05-result` 的双手持单和转头看屏。

校准用 `cast_detail/*.res` 的 `garment` 表面。`dev/cast/hand.py` 已从袖口起换掉 FBX 手掌，原指骨位置不足以判断接触。用 `02-wrist` 看腕根而非拇指是否压在托面，`04-register` 同时看左手对桌面间隙 `left_gap`，`05-cuffs` 看转腕时袖口是否避开台沿。对照 `03-inside`、`05-inside` 和各自正面：文字朝工作人员，拇指在印面、其余四指在背面。`left_grip/right_grip` 的 `inset` 是拇指伸入量，`cut` 是皮肤网格边穿过纸平面时越过纸边的深度，单位米。

- `dev/qa_clinic_windows.gd`：使用隔离存档和独立的 `FLOOR_PROTOCOL_QA_DIR`，图形模式 `--path Build/floor-protocol --resolution 1600x900 --script res://dev/qa_clinic_windows.gd -- --development --five-day-dev`。看 `clinic-windows.json` 的 `failed: 0` 和日志 `CLINIC_WINDOWS_OK`。先看 `01-03-hall`、`01-02-open`、`03-open`、`04-05-open`，再看 `near-*`、`01-wrong-window`、`02-balance`、`03-till`、`02-paused`、`04-05-paused` 和 `01-duty`。对照 `home-*`、`community-mail`、`diner-tea`、`grocer-tea` 和 `laundry-cloth` 核对日常物件。继续用 `qa_neighborhood_till.gd` 核对真实扣款、重复输入和持有者；两人联机另查 02 查询不泄露同伴余额、03 发药只给购买者。

- `dev/qa_district_light.gd`：北街坡道至 36 处门洞、两处折返平台和各交互站位；检查梯面、扶手净空、楼板补口和原窗。配合 `dev/qa_scene_wayfinding.gd` 看三层蓝白图标和标牌朝向。
- 同一轮看 `clinic-entry-strips`、`clinic-test-strips`、`clinic-bed-strips`：字和箭头朝向来人，地贴不闪、不浮、不盖住交互。再看 `clinic-ward-door`、`clinic-foot-tags`、`clinic-training`：挑牌不挡人员卡，床尾、床头和图上号码一致，平行杠中间可走通。路径查询包含八个床尾和训练通道的前中后三点。
- `dev/qa_street_grades.gd`：实物支撑面，双向复用每段左中右三条测线。另用旧楼上或旧楼梯存档确认恢复到可站处，不落进消火栓柜。
- `dev/qa_five_day_continuous.gd`：第三天从《蓝布边》进《多敲一下》。推车、退让、看签收牌、推轮椅、关实隔离门。06 转接后到 204，先翻照片再看留言。三楼按 E 或点试音键敲 1–4 次；停手后用 A/D 或点甲乙键接通，F 能重读。退出、重进和试音都不能替人作决定。一路回到一楼，E 直接领包。
- `dev/qa_clinic_shift.gd` 与 `dev/qa_bedside_arrival.gd`：在林护士等候时另去西药房开柜台，回程按住 Q 看示范，中途松开再接续。隔离门、取药窗口、院内电话、收货处之间不可串键。保留 `qa_observation.gd` 的 04/05/07 和 `qa_bay_six.gd` 的旧存档入口。
- `dev/qa_five_day_rules.gd`、`dev/qa_five_day_world.gd`：两种接线、序号过期、试音途中保存和旧版已开始示范的接续。连续路线默认认出桂兰；环境变量 `FLOOR_PROTOCOL_CLINIC_LINE=echo` 走另一条线。
- 同一候选上补看两人联机的异步操作：一人在三楼试音，另一人不能在一楼代接；听完前不可抢答。静音看灯和点阵仍可判别。第四天办完路线事项后，打开林护士发来的窗台照片，试听的间隔和接通的回音都应与第三天一致，切走即停。两种选择的照片、叫号屏和夜间记录应各自对应。
