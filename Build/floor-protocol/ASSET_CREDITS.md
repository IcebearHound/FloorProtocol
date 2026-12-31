# 资产与许可

## 槐荫驿站 · 101 留站灯

第一天柜台与餐桌上的红提灯（`assets/fieldwork/night_post_101.glb`）改编自 [Night Post 夜邮提灯 1.0.0](https://axis-godot.fondsnipe131072.chatgpt.site/lantern/)，保留活动提梁、偏焰和邮徽，调整漆面并加装 101 号牌。基础模型与贴图为 Rajil Jose Macatangay 的 [Lantern 01](https://polyhaven.com/a/Lantern_01)（Poly Haven，CC0）。夜邮新增部分按[游戏与教学许可](licenses/Night-Post-1.0.0.txt)随游戏使用，不单独分发。

## 角色动作 · 100STYLE

玩家和人形 NPC 的动作库（`assets/motion/100style.tres`）改编自 **The 100STYLE Dataset - Ian Mason**（[作者与作品页](https://www.ianxmason.com/100style/) · [原始 BVH](https://zenodo.org/records/8127870) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)）。截取静止、前后走跑、左右侧移、双脚跳和风格动作，转换坐标和单位，消除整段位移，混合、重采样、对齐脚步并适配角色骨架。平衡车、摩托前后座和车厢坐姿用这些片段的重心和上身动作配合游戏内支撑点制作。未附原始 BVH。随包署名见 `licenses/100STYLE-CC-BY-4.0.txt`。

## 2026-12-29 无人机

公开工程的四轴机架、配送挂具、商店图标和旋翼合成音由本项目制作。有授权的本地版本另使用 Omar Zarzoura 的 Tactical Drones and Recon UAVs / FPV Strike Drone（TacticalDrones3D v1.0 FREE Sample）。按随包许可改装为民用货运机：拆除原载荷，按材质合并机身部件，分离四个桨轴，增加货架、导航灯和纸箱。仅在完整游戏中使用，仓库不含原始文件、贴图或改装后的独立模型。

## 公路车辆

**Vehicles by Bakerheit** · [Bakerheit](https://bakerheit.itch.io/) 的 BWC、Frack、Spagatti 车包（Bakerheit Credit License 1.0）。完整游戏中使用经座舱装配和多级简化的车辆；不随公开源码分发这些文件或改装模型。装配工具和游戏内驾驶、乘坐、换漆逻辑由项目制作。[本机资源装配](assets/rides/Elva.md)

## McLaren Elva

项目方提供的 `McLaren_Elva.zip`（内含 `McLaren Elva.glb`），经确认可将优化模型随公开工程分发。拆分可动件，重做琥珀色车漆、内饰与灯组，补齐门槛、加油口和尾翼支撑，合批简化车身与轮胎，使用自制合成音效。原件未收入仓库。[资源与制作步骤](assets/rides/Elva.md)

## 2026-12-27 槐荫里巡线

铁艺围墙、槐叶标记、平衡车、双人坐垫、后座扶手、脚踏、转把、指示灯与开源版勤务车架均由本项目在 Godot 中建模。商店图是游戏内实物的渲染。墙体沿用住宅材质库的表面贴图。

Windows 可玩包另使用项目方提供的 Bikes v1.0（Night Riders Pack）的虚构车型 Kodiak Heritage。按随包许可在游戏内改装：拆分车轮和转向总成，去除原支架、车座和握把，转换坐标、材质及索引，装配双人骑乘部件。许可原文见 `licenses/Night-Riders-Bikes-v1.0.txt`。该车型只随完整游戏打包，公开仓库不提供压缩包、GLB 或改装后的独立模型。源码版默认使用原创勤务车；持有素材许可的开发者可按开发版说明本机烘焙。

## 2026-09-30 主界面索引模型精细化

主界面保留 16 件交互物品。桌子、椅子、电话、茶杯、钢笔、文件夹、文件盘、挂钟与实体画框来自索引 `AssetPack/Scene/ModernOfficePack`；对讲机从 `AssetPack/Object/HorrorKit-V2.0/Mesh/OBJ/HorrorKit-V2.0.obj` 的 Radio 系列对象提取，使用同包 RadioBake-V2.0_1024.png（作者 3Dexter，https://3dexter.itch.io/retrohorrorkit）。出口门已移除，保留初版混凝土走廊尽头墙体。告示板使用 PictureFrame 原始框体与索引 BACKROOMS/Concrete033 的污旧混凝土贴图，身份档案与末班时刻使用同包 Binder 模型，放入索引 Hospital_assets/hospital.blend 的 Cabinet_3 第一层抽屉；柜体保留 2,712 三角面及原始圆角、把手与 Chairs_tables_1 四张 PBR 贴图。第一层前板及把手按作者原始连通部件分离，仅用于动画；内部使用索引 ModernOfficePack/PaperTray 的原网格与原贴图，保留各自 UV。文件正常厚度 1.8cm，点击抽屉后移近俯视，Esc 合上并返回。原先增加的木质书柜已移除。出口标牌只保留 PictureFrame 原始画面正面的四个三角形，移除实体框体。

完整来源、项目副本与 SHA-256 在 `assets/menu_registry/sources.json`，每个场景物品的模型对应及三角面统计在 `assets/menu_registry/props.json`。原始 Library 文件未改动。保留原始 UV，电话机身/听筒和画框/画面的 OBJ 原始分组分别绑定源材质；仅在离线构建时调整尺寸与摆放。PBR 使用包内 Base Color、OpenGL Normal、Roughness、Metallic、AO 和台灯 Emissive，并开启 mipmap 与 GPU 压缩。许可状态沿用各来源的 RESOURCE_INDEX.md，不新增或推定授权。

2026-09-25 食物与背包更新：Food Inventory Sprites - 50 Pack（Polyy，CC0）选用 8 种食物的 96px studio / nopalette 图集，原文件复制到 `assets/food/`，许可见同目录 `LICENSE.txt`。人物背负及背包界面统一使用 [Survival PSX](https://elbolilloduro.itch.io/survival-psx) 的 `assets/library/survival/Backpack.gltf` 和 `Backpack.png`，沿用下方记录的 Survival.dae 原几何、UV 与贴图导入。

本原型运行时全部使用本地资产，不访问远程素材服务器。

## 2026-09-25 监控安装与电梯按钮修复

电梯内外控制面板改用 `Library/AssetPack/Scene/Minas/Models/Mines_Modu.fbx` 中的 `Button` 外壳、`B` 按钮网格和 `Textures/Button.png`，保留原始 UV 与纹理；转换脚本为 `Tools/map-v6/export-lift-controls.py`。七个楼层数字由游戏叠加。轿厢和门仍使用既有 elevator 资产；该电梯源资产本身不含独立按钮组件。Library 原文件未修改。监控继续使用已登记的 CCTV mini pack，仅校准安装位置与法线。

## 2026-09-25 界面、草地与恐怖效果

- 图标：本地 `Inventory_Phone/Prinbles_YetAnotherIcons (beta) (9_7_2023)` 白色 SVG，工程副本位于 `assets/ui/library_icons`，用于设置、手机、按键提示。保留已有 Humble Gift Smart UI、Retro Computer、Modular Inventory 界面素材与来源记录。
- 草地：本地 `Scene/assets/BinbunGrass`（GodotGrass）。工程副本保留草叶图集、噪声、风摆和着色器 include，改为不透明裁剪、低饱和配色及分块 MultiMesh。Library 原件未改动；本地目录未附额外明确许可声明。
- 后处理：RastalR 的 **Retro Horror FX Toolkit 1.0.1**。复用 VHS 和 Security Camera 组件；保留 `addons/retro_horror_fx/LICENSE.txt` 商业资产许可证及原文档。主画面效果由剧情危险/傍晚状态驱动，监控效果只作用于光学画面，设置可统一关闭。
- 怪物：复用已登记的 `character/wrapper/MonsterPSX` 与 `character/frankie/big frankie` 角色，接入住宅追逐和撤离表现，沿用已有角色素材来源与许可记录。
- SpiderBot 底座：从本地 `character/LowPoly_SpiderBot_Rzenn.fbx` 提取原 Body 网格制作托座，保留原始 UV/材质；源文件没有独立充电器，此处属于原底盘的改装件。提取脚本 `Tools/map-v6/inspect-spider-source.py`，工程副本 `assets/library/device_fittings/spider_chassis_dock.glb`。取代此前 SciFi 平台底座。
- 储备柜：继续使用 House 原始 Bathroom_cabinet 及门板。柜内饮水使用既有 `Object/food/WaterBottle.fbx` 的工程转换模型，统一世界空间缩放，保留原比例；两层共用同一份储备物资。

## Survival 物品图标更新（2026-09-24）

新增 `assets/ui/survival_icons/` 中的透明底图标，直接渲染本地 Survival 包的原模型与贴图：Lantern（手电）、Battery、band（绷带）、Antiseptic（原急救用品图标，现由下述 Health_packs 替换）、Antibiotics（药品）、Cylinder.003 / Water（水）、Cylinder / Can（罐头）、Trunk（材料）、Bengal（职业工具）。未将模型 UV 贴图当作图标使用。原始文件保持不变，来源及哈希见该目录 `sources.json` 与 `assets/library/manifest.json`。生成脚本为 `dev/import_survival_icon_models.py`、`dev/render_survival_icons.gd`。沿用下述本地素材授权记录；包内没有对应模型的专用任务／设备物品沿用原图示。

急救用品图标采用 [MoraAzul](https://moraazul.itch.io/) 的 [Health_packs](https://moraazul.itch.io/health-packs)（itch.io game_id=3499188）。作者页面于 2026-09-26 标注 Creative Commons Attribution（CC BY，未注明版本）。使用本地 `Library/AssetPack/Object/HealthPack/FBX/BigHealPack.fbx` 及共用原始颜色贴图，保留原几何与 UV，以正交相机和灯光渲染为透明底 128×128 PNG。图标与来源哈希见 `assets/ui/health_pack_icons/`，复现脚本为 `dev/render_health_pack_icons.py`。

## 0.6.1 Survival 手电

第一视角黑色手电来自用户本地 `Library/AssetPack/Object/Survival.rar`，模型成员 `Survival/Models/Survival.dae` 中的 `Lantern`，纹理 `Survival/Textures/Lantern.png`。仅抽取该道具；`Torch` 节点是木火把，没有用于手电。按 0.315 米长度规范化，握柄中心为原点，灯头为本地 -Z；保持原纹理和源模型比例。来源和 SHA256 记录在 `assets/library/manifest.json`，导入脚本为 `dev/import_survival_flashlight.py`。该本地素材已由用户于 2026-09-14 确认可商用，源归档未修改。

双臂继续使用 WRAD_ARMS 的原骨骼和纹理，动作由运行时骨骼求解生成；未冒称为素材自带动画。

## 本地素材商用确认

用户已于 2026-09-14 明确确认：“所有本地素材均可商用”。本地模型、角色、纹理、音乐和音效据此记录为用户已确认可商用。确认记录保存在工程 `assets/licenses/local-assets-commercial-use.md`，试玩包对应 `licenses/local-assets-commercial-use.md`。各资源的原始来源、作者署名和许可文本继续保留。

| 内容 | 来源 | 许可与记录 |
|---|---|---|
| Painted Plaster Wall：颜色、OpenGL 法线、粗糙度，1K | https://polyhaven.com/a/painted_plaster_wall | CC0；官方文件元数据与许可页面保存在 `assets/licenses`，三个文件均验证与官方 MD5 相符 |
| Noto Sans CJK SC Regular | https://github.com/notofonts/noto-cjk/tree/main/Sans | SIL Open Font License 1.1；完整文本 `Noto-OFL.txt` |
| Godot 4.5.1 引擎与官方 Windows 导出模板 | https://github.com/godotengine/godot-builds/releases/tag/4.5.1-stable | MIT；完整许可 `Godot-MIT.txt`，第三方依赖通知 `Godot-COPYRIGHT.txt` |
| 员工仪态海报 | 本次对话通过内置 GPT Image 根据用户参考图生成 | 工程内文件 `assets/textures/employee-conduct-poster.png`；提示词与生成记录见 `GPT-image-prompt.md` |
| 基础建筑、示意图、图标、胶片效果 | 本项目代码生成 | 原型自制资产 |
| 家具、管道、医疗物品、工具与员工模型 | 用户提供的 `E:/GameDevelop/Library/AssetPack` | 逐包路径、采用数量和许可情况见 `LIBRARY_CATALOG.md`；原始档案未修改 |
| Sci-Fi Essentials、Modular SciFi MegaKit 的设备道具 | Quaternius，用户 Library 中 Standard 包 | 包内 `License_Standard.txt` 明确 CC0；保存在 `assets/licenses/library` |
| 7 首情境音乐 | Clément Panchout，用户 Library/Music | 用户已确认可商用；按原文件名保留作者署名 |
| 33 个异响音效 | ROHHSA，VOL4PT2-FREE | 用户已确认可商用；按包内 README 署名，原 README 随包保留。工程中的 006、008、040、055、071、095 仅去除 RIFF 声明结束位置之后的文件尾，所有 PCM 采样和格式信息原样保留 |
| 基础环境低音、规则铃、脚步、设备声、心跳 | OpenAI Sound 生成并剪辑，替代早期 `generate_assets.py` 合成版 | 见下方「现场拟音与交互反馈」 |
| 地砖材质 | `generate_assets.py` 原创生成 | 无第三方素材依赖 |

下载的 CC0 与 OFL 资源允许商业使用。再分发字体时保留 OFL 许可，分发引擎时保留 MIT 与第三方依赖通知。本工程没有将第三方素材重新声明为自制。

0.2 版按照用户明确要求，将本地 Library 提供的素材整合用于本机原型。用户已于 2026-09-14 确认所有本地素材均可商用，当前许可记录已同步更新。完整源档案、原始音乐和原始模型包未对外上传。



## 0.4 角色与封闭翼区

Character 八个源包共保留 95 个员工源资源、26 个怪物和一套手臂。实际员工面板仅显示 81 个正常员工，26 个怪物用于四类遭遇行为。Extras 的 34 个模型复用完全相同的主包资源。逐模型来源与 SHA256 见 CHARACTER_CATALOG.md、assets/library/manifest.json。全部新增角色素材已由用户确认可商用；WRAD_ARMS 双臂保留包内 CC0 说明。程序生成的骨骼动作、姿态调整与运行时蒙皮不改变原始模型许可。

封闭翼区从 Quaternius Modular SciFi MegaKit Standard 包导入 12 个候选模型，实际使用 Column_Round、Prop_Cable_3、Prop_Computer、Prop_Fan_Small、Prop_PipeHolder、Prop_Vent_Wide 六个新增键，均适用包内 License_Standard.txt 的 CC0。翼区同时复用现有办公、医疗、工业陈设。

BACKROOMS 包的两张表面贴图用于新翼区；该用户提供的本地归档已由用户确认可商用。具体成员路径记录在 assets/library/manifest.json 的 wing_surfaces。没有改动原 Library 档案，也没有上传原始素材包。


## 0.5 废弃收容楼

新增 Abandoned_House 的桌椅、床架、床垫、帘幕、铁架、旧电器、蛛网等分离道具，Metro_PSX 的灯具和候车家具，Sewer 的霉蚀混凝土与砖墙表面，Mine 的锈金属与地面格栅表面。均来自用户 Library，已由用户确认可商用（2026-09-14）。

55 个候选道具 key 包含同源派生；当前地图采用数量见 LIBRARY_CATALOG.md。抽取保留源节点与材质依赖，姿态、尺寸和碰撞修正不改变原素材许可。12 张表面材质中泥地作为备选。积水着色器、建筑分段、铁网、碰撞和路线由项目代码生成。

## 现场拟音与交互反馈（2026-12-27）

以下成品使用 OpenAI Sound 生成的音源，经离线选段、分层、均衡及电平调整后入库。游戏直接读取成品，不依赖生成服务。

- `assets/audio/enemy/`：36 段敌人发声，包括巡游吐息、寻人低语、舌响、发现目标时的呼号、冲刺嘶吼、凝视客的复调喉音和受惊退缩。使用 OpenAI Sound 生成的非语言音源，分层变调、剪辑并加入短反射，混为单声道供场景空间定位。夜班预警、手铃与对白仍使用各自的独立音轨。
- `assets/audio/footfalls/`：本项目用 OpenAI Sound 制作两组无对白拟音，剪出重靴、搭扣、硬跟、布料、橡胶、湿掌和拖擦七组声音。重组为八种步态，每种四个 48 kHz 单声道落脚声。凝视客另取工程 `assets/treads/water_*.wav` 中的水花。制作源见 [heels.py](../../Tools/game/last_service/heels.py) 和同目录 `sole_cuts.wav`。
- `assets/audio/field/`：锁具、卷帘、储物柜、抽屉和货物的 13 种动作；门把回弹与触底、轻敲与撞门、柜内动静、电梯到站、电话、收音机、录音、判定提示和值班室桌面拟音。
- `assets/audio/field/clock_*.wav`：一楼挂钟的两声擒纵、餐厅吊扇与楼板受力声。用 OpenAI Sound 生成三段原始拟音，剪成四条 24 kHz 单声道素材；吊扇做了交叠循环，转速跟随实际扇叶。
- `assets/audio/desk/`：通用 UI 的 11 种反馈；`assets/ui/registry/register_*.wav`：设置页的翻纸、扣合与刻度。背包开合复用 `bag_open`、`bag_close`，在 UI 总线上播放。
- `assets/audio/`：室内底噪、脚步、心跳、规则铃、门、点击、成功、设备操作、袭击、四类夜班预警、地铁和侦察机器人损毁（`robot_break.wav`）。`assets/treads/`、`assets/audio/registry_rain/`、`assets/steep/dry_cup.wav`、`assets/landing-*.res` 及第三夜倒放呼吸见各场景条目。

早期版本的合成工具只作历史参考。第三方音乐、33 个异响、值班室惊吓音轨与对白沿用各自来源和署名。

## 夜里车库的动静

无头鸡、羽片、落地动作及后门玻璃裂片由本项目程序建模与动画生成。门口的两个垃圾桶和桶盖沿用原住宅模型。`assets/audio/seventh_echo/` 中的配乐 hollow_roost、落爪声 talon_0 至 talon_4、玻璃撞碎声 patio_impact、落地声 wing_drop 和木板敲击声 plank_seat 由本项目使用 OpenAI Sound 生成并剪辑。其余门锁、五金、帆布和搬放声沿用工程既有素材。

## 0.7.1 原创合成音效（历史版本）

assets/audio/attack_grab.wav、attack_hit.wav、attack_fall.wav、attack_breath.wav 由本工程 dev/generate_attack_audio.py 生成。使用确定性的噪声、滤波及正弦振荡合成衣物摩擦、重击和呼吸层，没有使用外部录音样本。沿用现有怪物、双臂和 Survival 手电模型及其原始来源记录。


## 0.7.2 背包与动作拟音（历史版本）

复用已入库 scifi/Prop_HealthPack、scifi/Prop_KeyCard、exploration/Voice_Recorder 和 EMF_Detector。Survival 手电及 WRAD 双臂保持原有来源。小型双电池网格、背包 HUD 图标由工程代码生成。dev/generate_inventory_audio.py 使用确定性噪声、滤波和振荡生成 13 个原创单声道 WAV，未使用外部采样；文件为 assets/audio 下的 bag_open、bag_close、cloth、switch、battery_insert、bandage、recorder_arm、scanner、pickup、work、step_metal、step_heavy、step_scrape。四个处决合成音效继续沿用。


## 0.7.3 物资模型、图标与武器

从用户确认可商用的 Library/AssetPack/Object/Survival.rar 抽取 Knife、Axe、Battery、Bandage、Backpack、Flare 的 COLLADA 几何、UV 与原始 PNG 贴图，保存为 assets/library/survival 下 glTF。刀斧原点按握柄规范化，刀刃朝本地 +Y；运行时依各角色手骨姿态绑定。导入记录与纹理 SHA256 位于 manifest.json，工具为 dev/import_storage_weapons_v073.py。

11 类物品图标均由 dev/render_item_icons_v073.gd 通过 Godot 渲染实际带贴图模型，输出 assets/ui/items。使用 Survival 手电、电池、绷带、信号器，Exploration 热像仪、EMF 和录音机，SciFi 工作证与管形道具，以及 HorrorKit 收音机和 Office 档案夹。未把 UV 展开图直接当物品图片。溅血为程序生成的颗粒和绘制图形，不含外部照片。

本版以实际电池模型替换此前程序几何，物品图标替换此前线稿。原有声音、角色、地图贴图及许可记录继续保留。


## 0.7.5 末班列车

实体车厢来自用户 Library/AssetPack/Metro_PSX.rar 中的 Metro.glb，复用完整车身、座椅、扶手、玻璃与车门组成件，保存为 assets/library/metro/Metro.glb。模型分组及原始来源记录位于 manifest.json 的 metro_nodes 与 metro/* 条目。站台复用已入库 Metro 候车家具、灯具与垃圾桶，并加入同源售票机。源档案保持原样；商用依据为用户对全部本地素材的明确确认。

关门 / 滑移控制、站台建筑、轨道、标牌、灯组回显、异常人影、活体核验及悬浮对话框由本工程实现。列车玻璃使用透明材质覆盖，避免导入源 transmission 参数后遮住内部视线。

assets/audio/metro_arrival.wav、metro_chime.wav、metro_depart.wav 分别用于进站、门铃和发车。当前版本为 OpenAI Sound 生成并剪辑，替代原程序合成版。列车同行者继续使用现有 Character 人类外观和工程骨骼动画，来源见 CHARACTER_CATALOG.md。


## 0.8.3 街区、夜间登记处与装备

Downtown_City_MegaKit[Standard] 的 Downtown 建筑、道路模块，6twelve 便利店，ModernOfficePack 快递站家具与 CopyPaperBox、URBAN 候车亭和城市道具、Bui 城市远景图片来自用户 Library。原始文件、导入输出及 SHA256 记录在打包 manifest.json 的 district_sources 与 district_fittings_sources 中。

登记处使用 Library 已导入的住宅电话、纸张、台灯、办公桌椅、时钟与 Scene/Doors 的木门，墙地面采用现有 PBR 贴图。场景布置、界面行为与照明由本工程制作。

scenes/flashlight_closeup.tscn 是本工程自行构建的圆筒手电，包含金属灯头、握柄、散热环及镜片；替代第一/第三人称旧 Survival 手电呈现。第一人称不再显示 WRAD 手臂。旧模型仍可用于历史内容/图标，来源记录保留。

## 0.8.4 转运车队

新增 Library/AssetPack/Object/Suv/suvinterior.glb，保留内饰原始网格、UV 与贴图，玻璃材质在工程中调整。来源与 SHA256 记录在 manifest.json 的 rescue_sources。街边车辆仍用同包 suv.glb，窗外城市复用 Downtown。车队、资料袋、接待入口、灯光、坐姿与司机握持由工程制作。assets/audio/convoy_engine.wav 是由正弦谐波和确定性滤波噪声合成的原创发动机循环，无外部录音。


## 0.8.5 候车亭

新增 `Library/AssetPack/Scene/URBAN/Bus stops/busstop_clean_bench_round_roof.glb`，使用其内嵌原贴图。按长边统一尺度，入口转向道路，保留原许可；源路径及 SHA256 已写入资源 manifest 的 district_fittings_sources。路线站牌由项目内几何与 NotoSansCJK 字体构成。


## 0.8.6 守候段复用资源

卫生间实体无线设备复用已入库 HorrorKit 的 radio 子模型；搁板复用住宅木材贴图。守候者、破门者、木门、管道与空间音效均复用当前 Library 导入资源。新增的是场景摆放、时序和交互逻辑；没有新增完整人物配音或对口型资源。

## 0.8.7 住宅增补

新增 low-poly-cctv-security-camera-mini-pack 的 GLB 相机与底座、packages 包裹、mailTruck 配送车、modular_house_collection 床头柜和台灯。准确文件及 SHA256 见 manifest.json 的 home_v087_sources；CCTV 许可副本为 assets/licenses/CCTV-mini-pack.txt。现代床、衣柜、可开合冰箱与楼梯间由本项目制作，使用库内木材、织物法线等材质。

# 0.8.8 开发素材补充

Jacob — Game Ready OC v1.00，作者 [jupifox](https://sketchfab.com/jupifox3)，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。使用本地 Jacob 包；工程内重连贴图、归一化尺寸，移除展示场景地台与外轮廓副本；仅供开发者调试彩蛋生成。原许可：assets/library/neighborhood/jacob/License.txt。

Godot Skies / BinbunGrass 来自本地 Library 的索引入口，复制路径与源文件/工程文件 SHA256 见 assets/environment-v088-sources.json。工程副本调整路径、天空数值稳定性和草地参数。新增建筑/角色素材来源见 assets/library/manifest.json 的 neighborhood_v088_sources；未修改 Library 原文件。

0.8.8 住宅第二批使用 Abandoned_House 的 Sillon、Sillon_013、Closet_003、Librero_002、Mesa、Estanteria_002 等独立网格，另从 BUS Stop 抽取 Bus_stop_001 和 Bus_stop_sign。工程中归一化尺寸、摆放、调整家具织物/木材与站亭玻璃；精确节点与输出路径见 assets/library/neighborhood/extracted/index.json，来源文件及哈希仍在 manifest 的 neighborhood_v088_sources。床、台灯、床头柜、洗手台等继续来自 modular_house_collection，原始 Library 文件未改动。

## 槐荫 v6 医院改造

医院模块墙、地面、顶棚、窗框及基础家具来自 Library/AssetPack/Scene/Hospital_assets，参考 Madduck 的 [Modular 3D Hospital Environment](https://madduck.itch.io/modular-3d-hospital-environment)。项目重新布置为三层医院，并制作楼梯、护栏、入口缓坡和导视；保留原资源纹理。

手术床、病床和医疗隔帘来自 **Zertto — [3d (horror) assets / hospital-horror](https://zertto.itch.io/hospital-horror)**，采用 [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/) 许可。工程进行了 FBX 到 GLB 转换、材质贴图重连、尺寸及摆放调整，未改变原网格或降低贴图分辨率。Library 内保留原文件；逐文件核验见 `qa/hospital-sources/library-source-match.json`，转换记录见 `qa/hospital-sources/conversion.json`。

急救箱、药瓶、消毒液、绷带和药板使用 RETRO ASSETS LIBRARY 的 [PSX MED PACK](https://retroassetslibrary.itch.io/psx-med-pack)，来自既有 Library/AssetPack/Object/PSX MED PACK by RETRO ASSETS LIBRARY/GLB。原 GLB 复制文件与 Library SHA-256 一致；场景内归一化尺寸，并合并像素相同的图集材质引用。

## 槐荫 v6 下水道检修配件

阀轮与圆形检修口来自 **BlenderVoyage — [PSX Style Low Poly Submarine](https://blendervoyage.itch.io/psxstylelowpolysubmarine)** 的免费包，采用 [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/) 许可。使用本地 `Library/AssetPack/Scene/psx_sub_free` 中 GLB 的 HatchDoorValve、HatchDoorValve2、PortHole，保留原网格、UV、材质和贴图，独立提取、居中并调整场景摆放及朝向，输出 `scenes/neighborhood/sewer_hardware.scn`。Library 原始文件保持不变；七个源文件的哈希见 `qa/v6-submarine-library-audit.json`。作者页面与本地来源记录相符，未进行线上 ZIP 与本地文件的逐字节比对。

## 槐荫 v6 候车亭替换

使用已有 `Library/AssetPack/Scene/Bus_stop/Models/Stops/Stop.fbx` 中的 `Bus_stop_01.001` 和 `Bus_stop_01_0`，替换此前 `Stop_01.fbx` 的站亭。原 Bus_stop_01 图集（含海报）逐字节保留；工程副本重连错误文件路径，并提取两份网格、统一比例、调整玻璃及摆放，站名牌由本项目制作。所有非路径 FBX 属性、几何、UV 和连接均做哈希校验，Library 原件未改动。文件记录见 `assets/library/manifest.json` 的 `huaiyin_bus_stop_variant`，修复详情见 `qa/v6-bus-import.json`。沿用该既有包的来源记录，本地索引未提供额外明确许可声明。


## 槐荫 v6 物品栏（2026-09-24）

快捷栏与背包格子使用 **Bragorn — [Modular Inventory Sprites](https://bragorn.itch.io/modular-inventory-sprites)** 的免费 Sample-InventorySlotsSet.png。授权为 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。原图未改动；工程通过图集区域和九宫格拉伸组合常态、悬停与选中状态，未使用付费包。原作者、来源和使用记录见 assets/ui/bragorn/ATTRIBUTION.md。公寓家具及墙面、地砖、木门继续使用上述已有素材。

## 公寓搪瓷标牌字体

中文使用 Noto Serif SC（Adobe / Google），门牌数字使用 Oswald（Vernon Adams / Kalapi Gajjar / Cyreal），均以 SIL Open Font License 1.1 分发。字体及完整许可证保存在 assets/fonts；字体来自 Google Fonts 官方 google/fonts 仓库。

## 公寓入口沙发

使用本地 `Library/AssetPack/Scene/House Interior PSX Asset Pack.fbx` 的完整 `couch` 节点（工程导入副本 `assets/library/house_interior_v088/house.fbx`），保留 fabricsofa、wood3、atlas_living 的原始材质、贴图和 UV，仅归一化原点、布置位置并调整朝向。未使用 `House` 场景包沙发，也未改动 Library 原件；沿用本文件已有的室内包来源记录。

## 电梯、设备安装件与住宅门（2026-09-24）

电梯轿厢、扶手与门框沿用 `Library/AssetPack/elevator/elevator.fbx` 的原模型及贴图；控制面板使用本地 `- Classic 64 Asset Pack 0.6/Panels` 的 `panel_amp_controls.blend`、`panel_thermostat.blend` 和对应 PNG。机器狗充电平台使用 `Modular SciFi MegaKit[Standard]/glTF/Platforms/Platform_CenterPlate.gltf` 及原始 Trim 贴图。转换记录为 `Tools/map-v6/export-device-assets.py`，输出在 `assets/library/device_fittings`，保留原始 UV，未修改 Library 原件。摄像头和固定底座复用已登记的 `home/cctv`、`home/cctv_base`。车库卷帘从 House 原门板切分，保留纹理和 UV；客厅推拉门沿用原玻璃门。House 沙发缺失的 Fabric_15 绑定使用同包 `Fabric.jpg` 修复。


## EvMeshPro 对话组件（2026-09-24）

采用 Evan Williams 的 EvMeshPro，来源为用户提供的 `Library/AssetPack/Scene/EvMeshPro.unitypackage`。复用包内对话框/姓名框 PNG 和 SpeechBlips 音频，Godot 原生适配逐字显示、姓名配色、跳过、四种文字效果与历史显示；并非运行 Unity 的 C# 或 TMP。原始 `ReadMe.pdf` 保存在 `assets/evmeshpro/ReadMe.pdf`，第 7 页允许个人及商业项目免费使用。未导入示例角色、EmojiOne、TMP 或包内字体；中文继续使用工程现有 NotoSansCJKsc。逐文件 SHA-256、包 SHA-256 见 `assets/evmeshpro/manifest.json`，可由 `dev/import_evmeshpro.py` 重现。原始 Library 包未修改。

## 左下角四项状态条

Pixel Health Bar Asset Pack 2 — Adwit Rahman： https://adwitr.itch.io/pixel-health-bar-asset-pack-2 。使用本地原始 redblue / greenbar 图集，保留包内简洁图标与直边框，以最近邻 3 倍显示；具体裁切区域见 assets/ui/pixel_health_bar_2/SOURCE.md。


## 通讯录与录像光盘盒（2026-09-25）

使用 sodaraptor 的 `Free_PSX_Case_Template`（本地 `Library/AssetPack/Object/Free_PSX_Case_Template`）。保留原 `Models/psx_case_NTSC.obj` 的顶点、法线、UV 与六个分组，补齐原模型缺少的材质绑定，使用该包 Blank Templates 原贴图。中文标题由游戏 Label3D 叠加。输出为 `assets/library/psx_case`，原 Readme 同目录保留，Library 原件未修改。


## Adwitr UI 统一皮肤（2026-09-25）

按钮、手机与弹窗外框、背包格子、设置滑块、开关、滚动条、对话框与姓名框使用 **Adwit Rahman / adwitr — [Pixel Button Asset Pack](https://adwitr.itch.io/button-asset-pack)**。下载了作者原始 ZIP、PBP-V2.png 与 PBP-Blank button.png；Library 保存原件。使用空白按钮的常态/按下帧，按原像素最近邻 2 倍放大、九宫格切片和染色；V2 图集中裁切开关及滑块。

作者页面允许任意修改、免费商业使用，并在 CC0 提问下回复“yes it is”。原 ZIP 没有独立许可文本，因此保留公开授权原话于 `assets/ui/adwitr/LICENSE.txt`，源文件哈希和裁切坐标见 `SOURCE.json`。手机和通用按钮使用 Adwitr；背包、储物与快捷栏统一使用 Bragorn Modular Inventory 的原始灰黑色图集（2026-09-26）。EvMeshPro 保留对话效果和音效，框体改用 Adwitr。物品与功能图标沿用以上已有资产及署名。

HUD 的鸡腿、水滴、闪电为本工程自制 SVG 像素图标，与原包图标保持相同尺寸及白色风格；不属于 Adwit Rahman 原包内容。


## 二楼卫生间窗户（2026-09-25）

复用既有 House 原 `Window_frame_009`、`Glass_004` 网格、UV 与材质；原木框复制为内窗扇并缩放，新增铰链与双向玻璃碰撞。删除此前新增检修通风管，未修改 Library 原件。

## 大型双开门衣柜（2026-09-25）

复用用户 Library 中 Abandoned_House/Models/Abandoned_House.glb 的 Closet.003 柜架与 p.051、p.052、p.053 抽屉及门板。沿用该资产现有授权记录，保留原木纹 UV、材质和金属把手；归一化为宽 1.38 米、高 2.30 米、深 1.06 米，移除中间隔板，补齐木背板与内部站立支撑，以容纳蹲姿角色。双门使用独立铰链动画。来源哈希及节点见 assets/library/large_wardrobe/SOURCE.json，可由 dev/export_large_wardrobe.py 重现。Library 原件未修改。

## 小区人行道与混凝土花池（2026-09-26）

使用用户 Library 中 PSX_Forest_Asset_Pack 的树木、灌木、蕨类与草模型，以及 ground-planters 的 Square-Section 混凝土围合模型。修正 OBJ/MTL 的绝对纹理路径，FBX 材质使用同包 PNG；不修改 Library 原件。地面复用既有 Downtown 人行道材质。来源及 SHA-256 见 assets/courtyard/sources.json。两套新资源本地未附明确许可文本，沿用用户提供资产的来源记录。

本轮园林重构使用用户提供的 `Library/NewTemp/lantern_pack.zip` 中 `lantern_9.fbx` 和 `lantern_13.fbx`，保留模型与金属材质，增加暖色灯罩发光和庭院照明。未使用 anime lantern alley 背景图片。种植区缓坡地形、条椅和小垃圾桶由本工程生成；阔叶及部分针叶树复用既有 House 模型与原贴图，搭配 PSX Forest 植被。生成脚本为 `dev/author_garden.gd`，布置数据为 `scripts/campaign/garden_plan.gd`。

所有低绿化边界使用 ground-planters 的 Mid-Section 原混凝土墙身与顶面、原 UV 及 PNG 贴图：提取单侧低围挡，沿绿化边界分段拼接并处理转角，内墙底部延伸至土面；围挡高约 0.252 米，向绿化内侧收进。House 门廊和入口台阶沿用原 Home_016 网格及 ConcreteBare 材质；未修改 Library 原件。公共铺装统一为同一水平面。

花池土面向内收进并与原低围挡高度匹配；条椅座面按休息区步道开口自动定向。后院池塘保留 House 的 grass_soil / SoilBeach 池床几何及 UV、Rocks 池岸石和 Water 原水面形状，整体抬高约 0.151 米与新铺装衔接，岸边平面使用人行道材质，池底使用原 SoilBeach.jpg。

## 庭院地栽花卉（2026-09-26）

使用用户提供的 FlowerArrangementPack_Godot，原件位于 `Library/AssetPack/Scene/FlowerArrangementPack`。仅导入 Flower 与 FillerFlower 独立花枝及对应材质、贴图，没有使用 Arrangements、container、花瓶、花盆、泡沫或塑料支架。庭院布置玫瑰、康乃馨、大丽花、小苍兰、白色小菊、满天星、金鱼草和紫罗兰共 8 类、781 株，组成 29 处花丛。保留原模型、UV 和贴图；关闭实例自定义替换色，使用原图集花色。按实际土面三角网格落地，完整花枝范围避让步道、休息区入口、池塘和既有灌木。生成脚本为 `dev/garden_flowers.gd`，逐文件来源及 SHA-256 见 `assets/courtyard/flowers/SOURCE.json`。Library 原件未修改。

## 手机应用重构（2026-09-26）

信息表情来自 `Library/AssetPack/HUD/vector-emojis/RESOURCE_INDEX.md` 中的 No Outline SVG：Grinning face、Face with tears of joy、Smiling face with heart-eyes、Worried face、Face screaming in fear、Sleeping face。复制为 `assets/ui/phone_emoji/` 下的六个命名图标，保留原许可 `License.txt`（本地文本声明 CC0），不修改原始 Library。聊天传输只使用白名单表情键，由各端渲染同一素材。

训练与导航复用资产索引中的 Prinbles YetAnotherIcons（`Library/AssetPack/Inventory_Phone/Prinbles_YetAnotherIcons (beta) (9_7_2023)/RESOURCE_INDEX.md`），使用既有 `assets/ui/library_icons/` 中的 Player、Levels、SolidArrow-Right、Exclamation、Star、Podium 等；许可允许游戏内使用及修改，禁止独立再分发原素材。商品、宠物和任务图标延续各自既有来源与授权。评估了 Smart UI 与 Adwit 血条索引，本轮训练面板使用容器布局及可伸缩绘制的进度条，未引入额外图集切片。


## 隔墙 · 槐荫里声场

`assets/audio/through_wall/` 中的《值夜簿》（register）、《墙皮下》（plaster）、《空腔》（hollow）、《抽筋》（tendon）、《分诊》（triage）和《下行线》（downline）由本项目使用 OpenAI Sound 原创生成。六段配乐经均衡、低频声像校正与循环交叠剪辑，以 32 kHz 立体声 Ogg Vorbis 收录。

同目录的楼板拖响、管道吞水、瓷杯震颤、刮墙、窗玻璃摩擦、电弧、钢丝颤响、搪瓷盘、推床轮和隧道风压由 OpenAI Sound 生成，经裁切、变速与动态调整，制成 24 kHz 单声道定位音效。

## 门外与停电配乐

`assets/audio/behind07/` 中的《门外》（at_the_door）、《断路》（dead_circuit）和危险转场短音《崩弦》（bow_snap）由本项目使用 OpenAI Sound 原创生成。两段配乐经均衡、立体声调整和循环衔接处理，短音保留自然混响尾声，均以 32 kHz 立体声 Ogg Vorbis 收录。

## UI 音效与地下配乐（2026-09-26）

早期 UI 反馈使用 Nathan Gibson 的 **Universal UI Soundpack**：https://nathangibson.myportfolio.com 。来源为用户资产索引中的 `Library/SoundFX/UI Soundpack/WAV/`，选取 Minimalist1–5、Modern1–4、Retro3。许可为 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。复制原始 WAV，无裁剪、重采样或内容修改，仅在游戏中调整增益。原许可保存在 `assets/audio/indexed/UI_LICENSE.txt`，随包副本为 `licenses/UI-Soundpack-CC-BY-4.0.txt`。

转运与地铁使用 SimonPeter 的 **Sounds From The Underground** 中 Terminal、Platform 1 完整混音，来源 `Library/Music/Sounds_From_The_Underground/Sounds From The Underground/`。作者：@SimonPeter.wav / https://SimonPeter.co.uk 。原始 WAV 不改动，运行时循环、调节增益及淡入淡出。原 Thank You.rtf 保留为 `assets/audio/indexed/MUSIC_SOURCE.rtf`，随包副本为 `licenses/Sounds-From-The-Underground-Source.rtf`。该本地说明没有独立许可条款，按用户提供素材记录来源，不推定 CC0 或套用 UI 音效的 CC BY 许可。

逐文件来源及 SHA-256 见 `assets/audio/indexed/SOURCE.json`，导入脚本为 `dev/import_ui_audio.py`。原七首 Clement Panchout 配乐沿用既有来源记录。

## German Shepherd — RetroStyle Games

[German Shepherd 3D Dog Model (Free)](https://retrostylegames.itch.io/german-shepherd-3d-dog-model-free), downloaded 2026-09-26. Author permission on the source page: “Free for commercial and personal projects.” Original FBX archive retained under `Library/AssetPack/RetroStyleGames-GermanShepherd`; runtime GLB contains the rig, 8 in-place animations and 2K PBR textures.


## Phone status — Humble Gift / Smart UI v1.0

Source: `Library/AssetPack/Inventory_Phone/Humble Gift - Smart UI v1.0/Sprites/3 - Progress Bars/`. Original PNG files 9, 10, 12, 13 and 14 are copied unchanged to `assets/ui/phone_status/`; runtime AtlasTexture regions remove transparent padding. Wi-Fi arcs and cellular bars are composed from the pack’s progress segments; battery uses its caps, border and fill. These are derived indicators, not dedicated Wi-Fi/cellular sprites supplied by the author. Original License.pdf and per-file SHA-256 SOURCE.json are retained beside the assets.


0.9.37 status refinement: Smart UI source segments remain in cellular bars and battery fill. Rounded battery outline, Wi-Fi arcs and the animated activity capsule are custom Godot drawing inspired by contemporary phone status layouts. `powerbank.svg` and the matching held powerbank mesh are custom project artwork.

## Five-day story props (2026-09-29)

- **StreetSigns / TheLoafbrr** — door-frame bolts extracted from `Library/AssetPack/Scene/StreetSigns/FBX/Bolt.fbx`, using the original textures in that package. Author reference: https://twitter.com/TheLoafbrr . The original README states “Creative Commons Attribution 1.0 International License”; wording retained as supplied. Converted to GLB, centered and scaled to 8cm. Original README copied to `licenses/Five-Day-StreetSigns-README.txt`.
- **Comida low poly** — pizza extracted from the `Plane` mesh using `Pizza.png` in `Library/AssetPack/Mini Market/Comida low poly/Comida low poly.dae`. Converted to GLB, centered and scaled to 42cm. No explicit license was found by the local resource index; no CC0 or commercial-use status is asserted. Source is retained in the user-provided library.
- **Classic 64 Asset Pack 0.6** — one loose wooden board extracted from `Wood/Wood_Pallet.blend` (`Pallet.002` after separation). Original mesh, UVs and `wood_pallet.png` retained; axes normalized and material converted for GLB. The package's CC0 statement is copied to `licenses/Five-Day-Classic64-Readme.txt`. This replaces the visibly bent fence beam in emergency window boarding.
- **URBAN / Metal trashcan** — original `metaltrashcan_open.glb` and `metaltrashcan_lid.glb` from `Library/AssetPack/Scene/URBAN/Litter/Metal trashcan/`, imported as separate packed scenes with original material. Runtime removes authored layout offset and animates the lid. Source remains in the user-provided library; no additional licensing status is asserted.
- **Third-night reversed breath** — `assets/five-day/reversed_breath.wav` reverses the edited OpenAI Sound effect `assets/audio/attack_breath.wav` by PCM frames.

## Main-menu exit sign and requested table lamp (2026-09-30)

- **Exit sign artwork** — supplied by the user as `C:/Users/IcebearHound/Downloads/exit1.jpg`. The file contains PNG data; copied byte-for-byte as `assets/menu_registry/User/exit1.png` for Godot import. The original green Exit lettering, escape pictogram and image proportions are preserved. User artwork provenance and SHA-256 are recorded separately from indexed models in `assets/menu_registry/sources.json`.
- **Black Table Lamp / Olaph** — downloaded at the user's request from https://olaphart.itch.io/black-table-lamp . Original Lamp.fbx and albedo, normal, roughness, metalness, AO and emission textures are copied unchanged under `assets/menu_registry/OlaphLamp/`. The authored model contains 8,580 triangles and retains its proportions and UVs. Source URLs, author, itch.io upload IDs and SHA-256 are recorded in SOURCE.json and sources.json. No additional license is inferred from the download page.
- **汇文明朝体** — copied from the user's indexed `Library/Fonts/汇文明朝体.otf`; used throughout the main menu and its physical signs. The existing Noto Sans CJK fallback covers missing glyphs.

## Main-menu first drawer and archive covers (2026-10-01)

- **Hospital_assets / Cabinet_3** — drawer cabinet extracted from the indexed `AssetPack/Scene/Hospital_assets/hospital.blend`. Its original 2,712 triangles, curved edges, handles and Chairs_tables_1 PBR maps are retained. The first drawer front and handle are separated along the author's connected components; ModernOfficePack/PaperTray supplies the fitted interior with its own UVs and textures.
- **ModernOfficePack / Binder** — the original folder faces are partitioned into cover and paper/ring material surfaces without adding or deleting triangles. The authored page UVs and cover fold/spine normals are preserved; each folder remains 1.8cm thick. Cover colour samples a plain worn panel from indexed `AssetPack/Scene/6twelve/Textures/CardboardPlain.jpg`; fine relief and roughness use indexed `horror-game-floor-generator-free/textures/CardboardBox_normal.png` and `CardboardBox_roughness.jpg`. Cover UVs are reprojected while original fold normals use UV2. Archive titles and stamps are project text in Huiwen font. Source textures are copied unchanged, with SHA-256 in sources.json; no additional license is inferred for these user-provided packs.

0.9.52 replaces both drawer archives with the user-requested **PS1_Leather_Notebook**. Source: `Library/AssetPack/Object/PS1_Leather_Notebook/ps1_leather_notebook_closed.blend` and `leather_notebook_uvtest.png`. Blender inspection confirms that the latter is the authored leather, buckle, spine and paper atlas linked to the closed model, despite its filename. All 100 source triangles and their UVs are retained in `LeatherNotebookClosed.glb`; axes are normalized, dimensions fitted to the drawer at 24 × 30 × 1.8cm, and material roughness set to .82. Both archives share the original atlas with slight tint variation and distinct Huiwen titles. This supersedes the cardboard archive material above; Binder remains only on the desktop registration book. Source files are copied unchanged and SHA-256 checked. The source index reports no explicit license statement; none is inferred.

0.9.53 adds distinct project-authored cover printing on the same unmodified notebook meshes and atlas. A spatial material dyes only the front-cover UV island: oxblood leather with fine gilt rules and a personnel seal, versus dark green leather with rubbed ink, a title panel and a two-column handover ledger. Original paper, buckle, spine and underside atlas colours remain unchanged. Fine surface response derives from the original atlas luminance; no replacement image or additional prop geometry is introduced. Cover headings, numbers and stamps remain Huiwen text attached to each notebook.

## Main-menu anatomical window fragments (2026-10-02, archived)

The giant head is extracted and sculpted from the previously imported `Characters_psx_01/Models/Rig/Male/Character_Male_34.fbx`, through `WindowVisitor/WindowVisitor.obj`. Original human UVs supply subtle monochrome surface detail; the closed head mesh is enlarged, subdivided and locally reshaped, with physically recessed anatomy. The six-toed giant foot is project-authored continuous 3D geometry, rebuilt with a continuous plantar contour, concave medial arch, broad big toe, descending small toes, an overlong second toe and a hooked extra toe. It ends at the heel and contains no ankle or leg geometry. Both use neutral shaded skin and a camera-synchronized isolated 3D pass, with one randomly chosen motionless fragment per 4.3-second manual or automatic illumination cycle. Authoring script: `Tools/game/Export-MenuWindowParts.py` (`--foot-only` preserves the existing head); source, manifold checks and SHA-256: `assets/menu_registry/WindowParts/source.json`. Library originals are unchanged. The existing character index provides no explicit licence statement; no additional licence is inferred.

## Main-menu horror audio (2026-10-02)

**Horror SFX Volume 1 - Free Pack — ObsydianX**, source https://obsydianx.itch.io/ , licensed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Copied from the user's indexed `Library/SoundFX/(OGG)_Horror_SFX_Volume_1_-_Free_Pack/`: `horror_01_drone_01.ogg`, `horror_01_stinger_synth_1_glitch_01.ogg`, `horror_01_stinger_drum_1_glitch_01.ogg`, `horror_01_stinger_drum_1_01.ogg` and `horror_01_stinger_violin_glitch_01.ogg`. Original audio bytes are unchanged; runtime gain, looping, footstep pitch variation and spatial attenuation are applied. Source paths and SHA-256 are recorded in `assets/audio/menu_horror/SOURCE.json`. The author's README/license is retained beside the audio and copied to `licenses/Horror-SFX-ObsydianX-CC-BY-4.0.txt`; Library originals are unchanged.

## 07 号夜班与检修灯（2026-12-14）

设施区的夜班服、面罩、听筒、票根和工牌由本项目建模，布面复用住宅的 Fabric028 贴图。四段预警音 assets/audio/porter_*.wav 使用 OpenAI Sound 生成的重踏与吸气、听筒、镜头电机和翻票声剪辑而成。检修灯沿用本地 Exploration 包的 Flashlight.fbx（assets/library/manifest.json），加装本项目制作的护圈、握片、滑动开关和灯尾指示盘。

## 七楼值班室 · 雨窗与 07 号门（2026-12-15）

以下美术由 OpenAI 内置图像生成工具为本项目生成。位于 `assets/ui/registry/duty/` 的五张图，制作提示要点如下：

- `plaster.png`：老式值班室的两色抹灰墙，起皮、洇水，正视平光。
- `leaf.png`：磨旧的绿漆门板，褪色的 07 喷字；锁、把手、铰链和门链另由引擎建模。
- `keys.png`：锈蚀的挂钥匙板和成排旧铜钥匙，正面视图。709 号红牌可单独晃动。
- `rules.png`：旧纸质《本层须知》，关于夜访登记和门外多敲一声的告示，红章、胶带。
- `relief.png`：穿深色衣服、侧头窥视的成年访客，透明底。门板、门框在同一 3D 场景里遮挡人像。

`assets/ui/registry/rain/` 中的美术由同一工具生成。正面雨窗将七楼雨廊 `passage.png`、伞下访客 `visitor.png` 和湿手印遮罩 `palm.png` 合成在一块玻璃上，窗边贴着 `notice.png`。读档楼窗共用湿手印遮罩。首日去驿站时，街角高楼的窗后沿用红伞访客和这张湿手印。菜单沿用干刷朱砂笔触 `stroke.png` 和横向旧档案纸 `docket.png`。

檐雨和叩击拟音使用 OpenAI Sound 生成并剪辑。`assets/audio/registry_rain/` 下的 `eaves.ogg` 是立体声檐下雨声，`door.ogg` 和 `latch.ogg` 分别用于叩门与金属颤响；`knuckle.ogg` 用于值班室雨窗、加载画面的楼窗和首日街角的回声。

“第七声”现场配乐与拟音（`assets/audio/seventh_echo/`）使用 OpenAI Sound 为本项目原创生成。七段立体声配乐分别以送亲队列、逆水、重影、载波、追逐、铁轨与病区弦乐为主题，经剪辑、动态调整和首尾交叠制成循环。木梁、水涡、纸面、磁带、绷裂、钢缆六段拟音按起音与余响拆分，降调后以单声道保存。

楼梯转角三扇门的[巨像和空间音效](assets/seventh_rites/README.md)分别由本项目使用 OpenAI 内置图像生成工具和 OpenAI Sound 原创生成。透明原画贴合可变形曲面，花轿、送葬船队和旋转戏楼由 `scripts/campaign/seventh_scenery.gd` 等脚本建模。三段单声道 Ogg Vorbis 是按玩家动作触发的非循环拟音。

## 槐荫里 · 住宅与随身物品

`assets/fieldwork/` 中的原画和材质由 OpenAI 图像生成工具为本项目制作。场景中的五金、布面、机身和读数分别由游戏网格与实时状态组成。

- `river_editions`、`rubber_leaf`：《槐荫》第 06、07 期的木刻风封面和橡皮树叶面。客厅杂志与卧室合订本共用两幅印样，叶脉沿每片卷叶的中脊展开。
- `foyer_oil`、`old_brass`、`porch_number`、`forget_me_not`：磨旧的入户门漆、黄铜、槐荫里 A02 搪瓷门牌、褪色碎花棉布。
- `carton`、`waybill`、`polyfoam`、`cold_chain`、`dispatch`：瓦楞纸、槐荫驿站面单、发泡保温层、冷链贴纸和喜鹊搪瓷站牌。收件信息、单号和签收状态由场景排印。
- `folded_linen`、`blue_stock`：街区折图与深蓝晒图的空白纸张，使用 OpenAI ImageGen 生成。街道、检修通道、路线和标记均由实际场景与当前进度绘制。
- `frottage`、`washer_stub`：石墨拓印和 4 号洗衣票使用 OpenAI ImageGen 生成。拓印上的检修段号和旁路模块取自本局存档。
- `safety_orange`、`hammertone`、`vulcanite`：设备橙漆、锤纹绿漆和硫化橡胶由 OpenAI ImageGen 生成；止挡、铸件、信号窗和滚花握把为游戏内建模。
- `shelter_tag`、`foam_tray`：一楼避难箱的磨损丝印标牌与凹槽衬垫。物资数量、短缺项、存入进度和三盏存量指示灯为游戏实时绘制。
- `extractor`：站台端部旧风井的铆接百叶与警示漆，使用 OpenAI ImageGen 生成。
- `signoff`：电视节目结束后显示的 4:3 停播测试图，使用 OpenAI ImageGen 生成。
- `ash`、`enamel`、`old_zinc`：封窗木纹、设备烤漆、折弯件和电源金属表面。
- `aid`、`battery`、`torch`、`bracket`、`power_station`：单件透明插画。食物、日用、洗衣、维修、避难、巡查与光学设备合绘在 `provisions`、`everyday`、`laundry`、`service`、`refuge`、`watch`、`optics`，格位与物品身份以 [item_icons.gd](scripts/item_icons.gd) 为准。

### 槐荫泉 · assets/fieldwork

饮用水瓶身画、封标（spring_label）与冷凝水珠高度图（dew_height）由 OpenAI ImageGen 生成。瓶口、螺纹、瓶盖、注塑槽和薄壁由工程按手部比例建模，表面与水线由 clear_pet 着色器绘制。
社区医院的急救箱铭牌、槐荫药房瓶贴（clinic_badges）和密封敷料、棉纱织纹（clinic_linen）由 OpenAI ImageGen 绘制；提手、搭扣、包边、合页、折叠敷料与琥珀瓶由工程建模。
槐荫药房 03 窗两款药包的封面、虚构批号和条纹图案（assets/neighborhood_life/pharmacy_parcels.png）由 OpenAI ImageGen 成套绘制。托盘、折封、分药瓶和备品格由本项目建模；处方笺、牛皮纸与瓶身复用项目原画 clinic_forms、effects 和 clinic_badges。
灶台汤底、面点表皮、蔬菜、笼屉竹编与瓷碗釉下画（kitchen_stock、bread_day、steamer_skin、china_ware）采用 OpenAI ImageGen 原画。porcelain_kitchen 按釉色、食材与盛食前后两套截面生成网格。
食堂专用搪瓷麦穗纹、碗底印字及釉裂磨痕（one_portion）采用 OpenAI ImageGen 原画。

07 回线的总机、门前包裹、活地板与悬空听筒四幅听觉意象（exchange_night）及调谐表玻璃（tuning_glass）采用 OpenAI ImageGen 原画。表针、波形、倒计时、接听状态与通话尾号由本局信号驱动。串音印象与游戏内实拍证据分开处理。

一层盥洗间的釉面砖（jade_porcelain）、四版芦苇花砖（returning_swallow）、潮湿石灰墙（rain_limewash）、双机控制面板（twin_fascia）、洗衣用品包装（flock_powder）及筒内湿衣（inside_spin）为 OpenAI ImageGen 原创贴图。游戏按房间切砖、给釉边倒角，电话和燕子由本局回线状态选取。旋钮、止水阀、线管和线头为程序化网格。

槐荫公寓电梯面板（brushed_call）为 OpenAI ImageGen 原画。游戏将数字、压印、登记灯和对讲按键叠在同一块钢板上，轿厢与放大操作共享图面。内饰混用项目内既有 WoodFine、old_zinc、old_brass、till_formica、returning_swallow 材质。七楼隔墙复用本作值班室的门扇、门链、访客与敲门声。

电梯对讲（lift_zhou、lift_upstairs、lift_mirror、lift_listen）由项目原创台词与虚构人物音色描述经下述 Qwen3-TTS VoiceDesign 离线合成，单独剪辑、均衡和混响后作为录音播放，无真人声音参考。

末班车的站台（opposite_track）、管线（cross_tunnel）、凝露（carriage_condensation）、玻璃掌纹（behind_glass）、燕纹椅布（night_seats）为 OpenAI ImageGen 原画。车窗按既有旅程位移计算视差；轮对、风噪、敲窗和制动声（axles）为项目自制的程序合成音轨。

07 回线磁带机（operator_deck）和下班后的六张印象（shift_prints）为 OpenAI ImageGen 原画。带轮、表头、按键、录音波形、进度和下一次接入由游戏驱动。印象不充当现场照片。

assets/fieldwork/exchange/ 的夜班接线员、总机和一〇一回话由本项目的原创台词和虚构角色描述在离线制作环境中合成，采用 [Qwen3-TTS 1.7B VoiceDesign](https://huggingface.co/Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign/tree/5ecdb67327fd37bb2e042aab12ff7391903235d3)（Apache-2.0）和 qwen-tts 0.1.1，不使用真人参考音频。另加原创电话滤波、走带轻抖、线路底噪、笔尖声、鞋跟和木板叩响。尾号由当局数字拼接，出包只带成品 PCM 录音。

六一二便利店、邻里餐馆、药房和加油站的柜台贴面、收银机外壳、飞雀热敏纸（till_formica、till_impactor、sparrow_receipt），以及四张票背网点印画（carbon_copy）采用 OpenAI ImageGen 原画。商品模型与背包、手持共用，销售数据和收款印章由游戏实时绘制。

### 槐荫里沿街商铺 · assets/fieldwork

加油站窗口和槐荫驿站的 24 款搪瓷铭牌（`fuel_plates.png`、`depot_plates.png`）由本项目使用 OpenAI ImageGen 原创生成，含图标、文字及营业、停办各版。窗夹、吊绳、插槽与台座按原柜台尺寸建模。游戏按实际业务状态换牌，取件码由原读码器实时显示。

槐荫里街面灯箱的八张套色广告（`street_trade.webp`、`street_glass.webp`）与活动印层（`street_ghost.png`）由 [制版脚本](../../Tools/game/bake-street-ads.cjs) 绘制，字模沿用 Noto Serif SC、Noto Sans CJK SC 和 Oswald。异常版（`street_trade_after.png`、`street_glass_after.png`）由 OpenAI ImageGen 基于原版广告重绘；汽服与照相馆双联画（`street_film.png`）由 OpenAI ImageGen 为本项目生成，人物与品牌均为虚构。背光、倒影、换画和印层动作在游戏内渲染。

小区门外、花园与电梯厅的摄影广告（`street_lift.png`、`street_avenue.png`）及对应异常画面（`street_lift_after.png`、`street_avenue_after.png`）由 OpenAI ImageGen 为本项目生成，人物、产品与场景为虚构。灯箱内的笑容、楼层灯光、海浪、视线、车灯、床单、脉搏和水面动作由游戏着色器驱动。

邻里餐馆与洗衣店（shopfronts）、六一二便利店与小满披萨（storefronts）、门楣与汤面灯箱（market_glass）、便利店营业吊牌（market_hours）、照相馆与落闸（studio_shutter）、手写黑板（pizza_chalk）、带走餐盒（pizza_carton）、烤饼表面及其裂口（oven_pie、last_supper_open）、双款汽水杯纸（xiaoman_soda）、店铺旧海报（xiaoman_prints）与虚构街坊的八张合照和随拍（xiaoman_album）由 OpenAI ImageGen 为本作生成。灯箱、挂架、霓虹灯管、餐盒装配和切片截面由工程程序建模。沿用原街区建筑、门窗与交互位置；原场景和物品授权见对应条目。

### 近景人物 · assets/cast_detail

81 套外观保留 Characters_psx_01 的骨架、躯干和基础服装贴图。头颈及手部取自 Dan Ulrich 的 **Body Female - Realistic** 和 **Body Male - Realistic**（[Blender Studio Human Base Meshes v1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip)，CC0）。[anatomy.npz](dev/cast/anatomy.npz) 保存裁切后的局部网格、轮廓和遮蔽数据。眼球、发束、眼镜、针织面罩、翻领和表情形变由工程生成，沿用各自的动作骨架。

五张虚构成年人物面部图集（plates_0、1、4、5、6）和三张服装图集（plates_2、3、7）由 OpenAI ImageGen 生成，保存为带 mipmap 的 Godot 纹理。游戏直接读取拟合后的网格和纹理；标定、重建及选人头像的更新步骤见[人物制作说明](dev/cast/README.md)。

### 异常住客 · assets/plus_one/remnants.glb、contact.glb、reflections.glb

搭肩客、纸人、箱中客、回潮客、异手、值班员面罩内的活动部件、末班车的四个受击人像、分机 101 接线员和浅水桥车窗里的乘客使用 [Blender Studio Human Base Meshes 1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip) 的成人头部、牙列、手、躯干及骨骼参考（Dan Ulrich、Paul Kotelevets，CC0）。工程重塑面部并制作眼球、缝线、发束、扭颈、衣物、指甲和可动的口腔。

末班车特写中的分片面壳、吊环、金钗、呼吸管、检票签、七鳃鳗的第二副咽齿及炉眼叶片由本项目制作。面壳沿用工程的 `assets/last_service/effigies.png` 和 `assets/fieldwork/rain_veils.png`，与对应乘客共用服饰。接线员的口含话筒、卷线、胸牌以及车窗乘客的帽、眼镜和袖箍由本项目制作。制作与动作支点见[异常住客造型](../../Tools/game/creature-sculpt/README.md)。

### 第一人称持物 · assets/fieldwork/field_hand.glb

手掌、五指和腕部取自 Dan Ulrich 的 **Hand - Realistic**（[Blender Studio Human Base Meshes v1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip)，模型元数据与包内 README 均标记为 CC0）。工程重做了关节蒙皮、指节与甲床细节、顶点着色、袖管、针织袖口及压扣。34 根骨骼、17 段握姿动画和一组握持修形保存在同一份 GLB 内，不依赖外部素材包。

[近景手臂](scripts/field_hand.gd) 按道具和动作采样姿态，分别从手和前臂的原服装贴图取色。动画的 `Socket` 在道具坐标系中定位腕部，`Forearm` 与 `Wrist` 的旋转相抵；调整动作时保留这三个骨骼名及起止帧。`UV` 与 `UV2.x` 保存静止网格坐标，`UV2.y` 区分甲面、衣料、皮革、铜扣和针织物，供[材质](shaders/field_hand.gdshader)使用。

手电正握动画 `Torch` 前 200 ms 四指从筒身下方收拢，200–300 ms 仅拇指推动滑钮（−14 mm 至 −20 mm）。`PowerGrip` 修形补足握紧时的掌根、虎口和指腹厚度，顶点色 A 通道记录指缝与筒身附近的接触遮蔽。两者只在持手电时使用。充电接头原有的旋锁动作独立保留在 `Plug`。

旁观视角的 `torch_palm.res` 将同一握姿拟合到上文两套 CC0 人物手模，保留 81 套外观各自的袖口、肤色与骨骼权重。四套早期工作服沿用原前臂，由[袖口烘焙工具](dev/bake_torch_sleeves.gd)生成 `torch_sleeves.res`，把掌根接到各自的衣袖上。

101 走廊留存录像：室内的喝止声用虚构音色描述和原创短句经上述 Qwen3-TTS VoiceDesign 离线合成，门外三种声音由工程已有的角色台词片段剪辑。双声道门闩、脚步与撞击声由 dev/make_corridor_tape.py 合成。画面为实时布景，通讯录沿用 waybill、hammertone、everyday、provisions 等 ImageGen 底图。

木板、瓷砖、干路、积水、泥地、隧道各四个落脚声（assets/treads），从 OpenAI Sound 生成的步行声中分离各步，按地面调整鞋跟、擦地声及飞溅。

4.9 版修复了住宅、便利店、餐馆、拖车区、野营道具、花池和登记室门的原模型贴图路径。抽屉柜与床铺等旧版分离遮罩改用同一材质的原图透明通道；住宅源包缺失的 Fabric_15、Wood_15、Plastic_03、Plaster_02 保留原材质参数，不用其他来源的贴图替换。

加油站三号位的店长、玩家中文对白（assets/after_hours/bay00–05.wav）使用本地 Qwen3-TTS-12Hz-1.7B-CustomVoice（Dylan）和本项目角色提示离线合成。dev/cast/forecourt.py 从项目原始「这儿漏了！来个人！」录音切出后半句，变速、分方位叠录，并用已有 cinder_signal.wav 指节声制作敲玻璃声（assets/forecourt/bay_*.wav）。游戏只用离线音轨。

assets/after_hours/ 的便利店与披萨店台词用原创文本和虚构人物描述经上述 Qwen3-TTS VoiceDesign 离线分角色连录，按呼吸分句，店外顾客加隔窗滤波。101 被当面拆穿后的四个字取自原有两段录音剪接，不使用真人参考。游戏内只播放分轨 PCM，不下载、运行或随包分发模型。

第四天领设备时的驿站员对白（`assets/after_hours/desk01.wav`）截取自本项目原有「设备都在这儿」录音的前 4.08 秒，停在「封窗的木条也装好了」。口型沿用 `dev/cast/speech.py` 从音轨取样。

小满披萨店外的紧急通告（`assets/after_hours/east_order.wav`，旧存档记录为 `east_call.wav`）沿用项目车内广播的 Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice（Serena）预设，以社区值班长的语气离线录制原创台词。分句校时、调音后加入号筒频响、压缩和楼群回声。`east_score.wav` 是 OpenAI Sound 为本作生成的原创器乐配乐，按电话、奔逃和楼群倒悬的切点混音。`east_street.wav` 用 OpenAI Sound 为本作生成的机动警报器和人群脚步，叠加本项目的双音提示、继电器、近处鞋声（`treads/tarmac_*`、`audio/footfalls/visitor_*`）和楼体异响。倒悬街区由槐荫里地图的住宅立面、屋顶和窗灯实时渲染。末尾隔窗镜头复用本关店主、听筒与接听动作。

街口与东门居民和群演的跑姿（`assets/after_hours/escape_*.tres`、`assets/after_hours/doubles/*.scn`）改编自 **The 100STYLE Dataset - Ian Mason**（[作者与作品页](https://www.ianxmason.com/100style/) · [原始动捕数据](https://zenodo.org/records/8127870) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)）。从 Neutral、CrowdAvoidance、Rushed、Angry、Followed 的 FR 片段截取跑步与回望，修正行进轴和循环接缝，重定向到项目已有的人物骨架。为疾跑延长步幅，重做支撑脚、腾空重心及摆臂轨迹。未附原始 BVH。

assets/coda/ 的末班车留言和听筒回音由本项目原创台词经 Qwen3-TTS VoiceDesign 离线合成（版本同上），另制按键音、听筒落座和线路底噪。车窗的回忆与物件重新使用 exchange_night、behind_glass、carriage_condensation、night_seats、clinic_linen、folded_linen、shelter_tag、vulcanite 与 old_brass 等原画。

### SAFE-07 交接区、七号梯与地下设施

`assets/safe07/printing/` 根目录及 `reception/`、`lift/`、`records/` 中的搪瓷牌、告示、车门、地图图签、票据、印章、仪表和点阵字版由本项目用 OpenAI ImageGen 原创生成。七号梯的 `panels`、`plates`、`reader` 用原图重制了钴蓝釉面和「原件核验」站牌。墙图和随身地图的房间轮廓取自场景。腕带和晚餐票按人印号，交档口显示被冒用的那一个号。七号梯的曳引声、断路器分合闸声与警号由工程在运行时合成。

接线员工牌、黄联、双笔纸带与核验章、住户副联的暗花、1988 年旧案陈列及六个结局的镜头底图均由本项目用 OpenAI ImageGen 创作。人物为虚构角色。现场仪表、姓名、时间、票号和签名由游戏另行绘制。制作记录：[回线物证](assets/backline/SOURCES.md)、[腕带与副联](assets/second_name/SOURCES.md)、[十月旧案](assets/october88/SOURCES.md)、[末班车](assets/last_shift/SOURCES.md)。

### SAFE-07 车载《入住须知》

`assets/five-day/arrival/safe07.ogv` 由本项目的 [分镜、动画合成和拟音程序](../../Tools/game/passenger-film/README.md) 制作，全片人物与场景由程序逐帧绘制，字形沿用工程内的 Noto Sans CJK SC、Noto Serif SC 与 Oswald。车内广播用原创台词和既有的 Qwen3-TTS-12Hz-1.7B-CustomVoice（Serena）预设离线录制。近场吸气声由 OpenAI Sound 生成，混音复用工程内的敲门、衣料摩擦和钢丝颤响等音效。游戏只播放成片。

101 的杯身和茶具使用既有的 china_ware 等原创材质，杯耳保留自本项目的 office/mug；assets/steep/dry_cup.wav 由 OpenAI Sound 生成的斟茶、水滴与瓷杯声分层剪辑而成。

庭院雪松由本项目在 dev/bake_courtyard_cedar.gd 中建模，沿用原庭院种植点的朝向与尺寸。树身使用本地 trailer 的 BarkDecidious.jpg 与本项目 ash、rain_limewash 纹理，针叶和风动为原创着色。

第四夜的脚印、电视水汽、床边积水和枕上压痕共用本项目的 carriage_condensation 与 palm 纹理。assets/landing-*.res 为 OpenAI Sound 生成并剪辑的湿脚步、滴水和振动声。

住宅的胶木座机、听筒、线圈和孔盘由本项目建模。assets/switchboard/ 中的胶木纹与总机号签使用 OpenAI ImageGen 生成，摘挂机、铃声、拨盘和棘轮音效使用 OpenAI Sound 生成。话筒中的对白沿用本项目角色和报号录音；拨号音由运行时合成。手部动作沿用本项目 fieldwork 手模及服装采样。

assets/turnback/platform-drop.wav 为使用 OpenAI Sound 生成并剪辑的站台落闸音效。同目录 enamel.png 使用 OpenAI ImageGen 生成，供二号站台核验牌与失联后的回退面板共用。

SAFE-07 值守电话的机身、听筒、滑梭及按键由本项目建模。assets/ward_castings/oxblood.png 为使用 OpenAI ImageGen 生成的深红胶木纹理。

SAFE-07 嵌墙屏的走廊底图、十二种设备图标、操作和回执图集，以及检修面板、键帽、旋钮与状态灯（`assets/fieldwork/terminal_{fascia,spectra,actions,readings,housing,controls,lamps}.png`）由本项目使用 OpenAI ImageGen 原创生成。设备名称、键位、工牌、读数与进度由游戏实时排印。

护士站内线由本项目建模。assets/visiting_hours/ivory.png（象牙色机壳）、glass.png 和 eye.png（探视海报的两幅印样）均为 OpenAI ImageGen 生成的原创美术，玻璃中的倒影随游戏内线索变化。

住宅厨房的门框、嵌板、五金件为本项目建模。assets/scullery/lacquer.png（漆木）、gabbro.png（磨面石）与 swallow.png（双燕瓷砖）是 OpenAI ImageGen 生成的原创材质。

槐荫里院路使用 OpenAI ImageGen 原创材质 assets/forecourt/concrete.png（水洗混凝土）与 sophora.png（落叶），沿用场地测绘中的接缝和植被遮阴。

「楼上还有一户」的面部纹理由 OpenAI ImageGen 生成（assets/fieldwork/listener.png）。头部、发束、外衣和手由本项目的 dev/bake_ceiling_listener.gd 建模。巨信中的两张客厅照（assets/fieldwork/upstairs_01.webp、upstairs_02.webp）由 dev/bake_listener_stills.gd 用住宅、餐桌吊扇和上述模型渲染。两套资源已随工程提供；重做照片时用 Forward+、960×600 窗口，把 FLOOR_PROTOCOL_QA_DIR 指向独立输出目录。

车道上的两个人由本项目建模。assets/fieldwork/ 下的 rain_veils.png（缠面）、rain_shrouds.png（衣片与签纸）、rain_brocade.png（暗花、麻布、铜和皮革）和 rain_plum.png（油纸伞面）为 OpenAI ImageGen 原创纹理。dev/bake_watchman.gd 调用 rain_atelier、rain_masks、rain_couture 和 rain_relics，生成含蒙皮权重的网格库 assets/fieldwork/rain_watch.res。伞骨与伞面由 shaders/rain_paper.gdshader 一起展开，衣料和湿发分别由 rain_weave、rain_locks 着色。门内水痕沿用本项目的 assets/ui/registry/rain/palm.png。

二楼窗外的攀附者沿用 Characters_psx_01 的 `Character_Monster_03` 躯干和原材质。头脸与双手在上述 Dan Ulrich 的 CC0 人体局部网格上改形，重新绑定肩、肘和腕，湿发由工程生成。街上的追光人沿用 Codyanka 的 The Wrapped V2（CC0）`MonsterPSX` 模型、骨架与三段原生动作，工程重做缠布、红绳、流苏和足底支撑。两者都取自工程已有角色库。`assets/fieldwork/rain_drowned.png` 为 OpenAI ImageGen 生成的面部与织物图集；`dev/bake_rain_guests.gd` 和 `dev/cast/rain_*.py` 将改形网格及权重存入 `assets/fieldwork/rain_drowned.res`。玻璃上的水汽和手印沿用 carriage_condensation 与 palm。 `assets/audio/field/rain_glass.wav`、`rain_slide.wav`（按压与下滑）和 `rain_taut.wav`、`rain_loose.wav`（布结收紧与松脱）使用 OpenAI Sound 生成的拟音，离线剪辑、叠层并调整音高与电平。

「雨巷归途」用 dev/bake_rain_echo.gd 在 Compatibility 下以 512×512 正交渲染两套雨衣，生成双幅轮廓 assets/fieldwork/rain_echo.res。路面的水纹和倒影由 shaders/rain_backwash.gdshader 根据行走方向、实地坡度和场景深度绘制，沿用本项目的 assets/fieldwork/carriage_condensation.png。手铃沿用项目音效 assets/five-day/authored/supper-bell.wav，座机沿用 assets/switchboard/ 下的拨盘和摘挂机音效。

联机扇巴掌的衣袖破风声和掌击声（assets/audio/sleeve_swish.wav、assets/audio/cheek_slap.wav）由 OpenAI Sound 生成，分别剪辑、分层混合。出掌沿用角色自身骨骼和 assets/fieldwork/field_hand.glb 手模。

槐荫里南门沿用 A09 原建筑；雨棚标牌、值班窗、金属包边及挂板由本项目建模。assets/sentry/ceramic.png（釉面马赛克）、two.png 和 alone.png（出入平安海报的两幅印样）为 OpenAI ImageGen 生成的原创美术。清晨手抄联的槐树与列车水印纸 assets/platform_stub/morning.png 也由 OpenAI ImageGen 原创生成，时间、口令、段号和车厢由游戏内本局记录绘制。锁屏印画 assets/last_landing/courtyard.png 与 upstairs.png 由 OpenAI ImageGen 为本项目生成，楼道灯、信号和电量随本局进程变化。

06 床柜上的旧合影（assets/bay_six/anniversary.png）为本项目使用 OpenAI ImageGen 原创生成的虚构人物照片。

隔离病房床头的折纸鹤纹样（assets/night_round/lucky_paper.png）为本项目使用 OpenAI ImageGen 原创生成的朱红槐花印纸。

手柄快捷面板（assets/dispatch_pad/field_remote.png）为本项目使用 OpenAI ImageGen 原创生成的复古搪瓷键盘底图。

西卧室等房间的窗帘织物（assets/night_round/swallow_linen.png）为本项目使用 OpenAI ImageGen 原创生成的槐枝与飞燕的棉麻印花。

固定警报外放器表面与共用电池检查面板（assets/night_round/pa_02.png）为本项目使用 OpenAI ImageGen 原创生成的锤纹钢质面板、穿孔喇叭罩与表玻璃。

住宅关机电视的反光层（assets/night_round/oxide_glass.png）为本项目使用 OpenAI ImageGen 原创生成的微尘、指纹和擦痕蒙版。

SAFE-07 食堂宣传画（assets/night_round/one_each.png）为本项目使用 OpenAI ImageGen 原创生成的纸本套色图《一人一份》。

洗衣房的收衣篮和搭巾（assets/night_round/cane.png、terry.png）为本项目使用 OpenAI ImageGen 原创生成的柳编纹理和燕子纹毛圈布。

机器狗搬运的双面 SP-4 备用电池铭牌（assets/night_round/sp4.png）为本项目使用 OpenAI ImageGen 原创生成的检验贴、齿轮闪电图标与磨损警示纹。

隔离区电梯钢门的拉丝、擦痕与旧胶渍底色（assets/night_round/lift_leaf.png）为本项目使用 OpenAI ImageGen 原创生成。

07 隔离梯滑轮起动与门锁咬合（assets/night_round/lift_drive.wav、lift_seal.wav）由本项目通过 OpenAI Sound 生成，经分段、单声道混音与动态调整。

旁路检修台的双色搪瓷铭牌底纹（assets/night_round/bypass_badge.png）为本项目使用 OpenAI ImageGen 原创生成。

设施夜班交接台的旧漆外壳与显示玻璃（assets/night_round/shift_log.png）为本项目使用 OpenAI ImageGen 原创生成。

B02 旧收费站的墨绿色锈蚀搪瓷铁皮（assets/night_round/petrol_enamel.png）为本项目使用 OpenAI ImageGen 原创生成。

周师傅四门箱内盖的门框固定件装配图（依游戏内实物重绘，assets/night_round/latch_etch.png）为本项目使用 OpenAI ImageGen 原创生成。

值班室抽屉里特别值班的走廊与末班车照片（assets/night_round/night_choices.png）为本项目使用 OpenAI ImageGen 原创生成。

末班车乘车凭证的旧防伪票纸（assets/night_round/ferry_stock.png）为本项目使用 OpenAI ImageGen 原创生成。

加油站抽屉送出和回扣、维修箱弹簧锁及车票按压的拟音（assets/night_round/drawer_slide.wav、drawer_catch.wav、case_clasp.wav、foil_press.wav）由本项目使用 OpenAI Sound 原创生成，经剪辑、变速及单声道混音。

特别值班的八个监控通道空场底片（assets/night_round/glass_hall.png、glass_ward.png）为本项目通过 OpenAI ImageGen 原创生成。人员、姿态、工作证、异常及回灯信号均由游戏运行时重建。

SAFE-07 寝室的敲门、回响、额外一击和餐票活页（assets/night_round/room_knock.wav、room_answer.wav、room_extra.wav、paper_throat.wav）由本项目使用 OpenAI Sound 原创生成，经单声道剪辑、变速与隔门滤波。

住宅楼梯转角的《晒衣绳》四张相纸底片（assets/last_landing/line_shirt.png、line_bare.png、line_door.png、line_close.png）由本项目使用 OpenAI ImageGen 原创生成。画面由观察角度和日历进度共同决定。

随身背包的蜡布内衬和物品查看用的皮革工作垫（assets/night_round/duck_case.png、inspect_hide.png）由本项目使用 OpenAI ImageGen 原创生成。

设施区老程的五盘原始录音（assets/night_round/watch_01.wav、watch_02.wav、watch_03.wav、watch_04.wav、watch_05.wav）为本项目编写和制作的虚构语音，使用 OpenAI Sound 合成中文干声，经剪辑、对白均衡、动态与磁带质感处理。随身录音机的磁带壳（assets/night_round/field_tape.png）为本项目使用 OpenAI ImageGen 原创生成。

设施区磁带机的冲压金属面板与窗口（assets/night_round/reel_bridge.png）为本项目使用 OpenAI ImageGen 原创生成。

设施物资箱的六格搪瓷内胆（assets/night_round/supply_drawer.png）由本项目使用 OpenAI ImageGen 原创生成。物品、数量和选中标记由游戏按实时库存绘制。

设施区伪人的逆向门镜（assets/night_round/watch_glass.png）采用本项目使用 OpenAI ImageGen 生成的虹膜、旧麻布、工装帆布与蚀铜纹理。门镜、包边、螺钉与随骨骼变形的防水工装着色由项目原创制作。保留原角色骨架与握刀动作。

A02 客厅木刻版画《槐荫路上》（assets/threshold_lane/crossing.png）由本项目使用 OpenAI ImageGen 原创生成。撑伞人、倒影、画框和玄关里的收伞、蒲扇、瓷碟与木饰面由项目绘制、建模。

《对灯》的窗后剪影（assets/threshold_lane/neighbour.png）由本项目使用 OpenAI ImageGen 原创生成。宿舍厂徽、套色字模、折闸、空调外机、水管、百叶窗和垂帘由 `dev/bake_river_press.gd` 与 `dev/bake_river_house.gd` 绘制、建模，使用项目内 Noto Serif SC 和 Noto Sans CJK SC 字体。

花圃底土（assets/threshold_lane/loam.png）由本项目使用 OpenAI ImageGen 原创生成。花梗、叶脉、筒花、花瓣和花蕊由 `dev/lane_flowers.gd` 生成；`dev/bake_parterre.gd` 按庭院原栽植点分区烘焙。

庭院草皮（assets/threshold_lane/couchgrass.png）由本项目使用 OpenAI ImageGen 原创生成。近景草叶和路缘石切缝由 `dev/bake_bank_edge.gd` 依据原场景的地形与路缘顶点生成。

奔跑与回气的近身拟音（assets/threshold_lane/breath_push、breath_wane、breath_draw、breath_let）由本项目使用 OpenAI Sound 生成，剪辑、降噪和混音为四段 24 kHz 单声道音效。

远景楼体（assets/threshold_lane/sky_006、sky_009、sky_012）由 `dev/bake_distance_blocks.gd` 从街区中的 Downtown City MegaKit 标准版原楼渲染五面外观并封装。原型作者 Quaternius，许可 CC0 1.0，见 `huaiyin_v6/assets/downtown/License_Standard.txt`。

槐荫渡 004 号船票（`assets/after_hours/crossing.png`）由本项目使用 OpenAI ImageGen 原创生成。窗下的铁皮船、明轮和乘客按票面的图案建模（`dev/bake_ferry.gd`）；坐垫下的暖气和木作见 `dev/bake_settee.gd`，剪票人的船帽、金属帽徽和手套见 `dev/bake_conductor.gd`。发条、出票、剪票钳和渡船汽笛（`assets/after_hours/berth_keys.wav`、`berth_ticket.wav`、`clipper_return.wav`、`berth_steam.wav`）由本项目使用 OpenAI Sound 原创生成并剪辑。

第四夜西卧床下的手与红绳由本项目在 `dev/bake_sleeper.gd` 中建模，指节弯曲与收手动作按游戏内的干电池尺寸制作。电池滚动、指节敲击与刮擦声（`assets/after_hours/cinder_*.wav`）由本项目使用 OpenAI Sound 原创生成，剪辑混合后随动作定位播放。

车窗上方的槐荫渡「四时」卷画（`assets/after_hours/river_bands.png`）由本项目使用 OpenAI ImageGen 原创生成。卷轴灯箱、双管吊灯、扶杆和皮带吊环由项目建模。吊环母件 `assets/after_hours/car_grip.res` 由 `dev/bake_straphanger.gd` 生成。

南、北卧室的菱格绗缝被面（`assets/after_hours/eider.png`）为项目使用 OpenAI ImageGen 原创生成。两套床架、床垫、被褥与抱枕由项目按原交互尺寸建模，重烘焙入口 `dev/bake_cottage.gd`。

二楼卧室的芦花飞燕墙纸（`assets/after_hours/reed_roll.png`）为项目使用 OpenAI ImageGen 原创生成。压腰线、踢脚线按房间实测剖面建模，重烘焙入口 `dev/bake_bedroom.gd`，墙纸按卷宽投射，墙面和浴室共用工程现有灰泥与瓷砖。

东门取下护腕后三次敲门的金属声（`assets/after_hours/post_tap.wav`、`post_knuckle.wav`、`post_shiver.wav`）由本项目使用 OpenAI Sound 原创生成，剪成三段独立音效，按手掌落点在游戏中播放。

东门黄护腕的织物、纸牌的旧纸底图（`assets/after_hours/porters_weave.png`、`porters_note.png`）由本项目使用 OpenAI ImageGen 原创生成。扣眼、缝线、皮边和垂绳随游戏模型构造；纸牌两面的字由游戏排印。

巨信钱包的槐荫里水塔版画（`assets/ui/registry/juxin_balcony.png`）由本项目使用 OpenAI ImageGen 原创生成。

暂停菜单的打孔票纸（`assets/ui/registry/shift_stub.png`）由本项目使用 OpenAI ImageGen 原创生成。文字、日期、印章和读数均由游戏现场绘制。

槐荫里站的陶板壁画《过江》、水磨石骨料与 24 款导向和设备标牌（`assets/fieldwork/huaiyin_{dawn,aggregate,signpost,services,marquee,portals,returns,fittings}.png`）由本项目使用 OpenAI ImageGen 原创生成。站厅拱肋、值班室、灯箱、屏蔽门和壁画分片按站体尺寸构造；车次与交接状态由游戏实时绘制。

七号设施新分区的 B1–B4、接驳安置站及家具机电模型（`assets/last_service/atrium_*.glb`）由本项目按[测绘底图和制作源](../../Tools/game/last_service/atrium/README.md)构造。对应印刷品、老照片、观察窗蚀花、织物、建材、机组编号与出厂铭牌、医用监护画面、导视和门牌（`assets/last_service/atrium_*.png`）由本项目用 OpenAI ImageGen 原创生成。资产中的人物和标记为虚构。

七号设施的周转箱、寄存箱、内衬和五金由本项目在 [dispatch.py](../../Tools/game/last_service/dispatch.py) 建模。号牌、领用存根、搭扣封签、漆面与提带（`assets/last_service/check_issue.png`、`check_pledge.png`、`check_lacquer.png`）由本项目用 OpenAI ImageGen 原创生成。

末班接应的岛式站台、车厢、剪票员、八种异常遭遇、返程隔离闸、接应厅和地面接应处（`assets/last_service/*.glb`）由本项目在 `Tools/game/last_service/` 建模。瓷砖与锈蚀层、婚服与行李皮面、面模、阅片灯与寄存票、剪票员面模与暗房底片等五张图集（`salt.png`、`passage.png`、`effigies.png`、`carbon.png`、`silver_halide.png`）由本项目使用 OpenAI ImageGen 原创生成。车身钢材、站内版画、纱布和旧面具复用工程已有的 `assets/fieldwork/` 素材；站名、信号、回执和人员数量由游戏按本局状态显示。

地铁的隔离病床牌、站名、八块错站牌、到站与返程灯板、接应闸牌、灯笼贴花和票戳（`assets/safe07/printing/metro/`）为本项目用 OpenAI ImageGen 原创的印刷图集。病房号、站台柱号、铸声厂避险编号与 SAFE-07 导视共用数字牌。

异常地铁的悬桥、剥开的车壳、机关、巨像和车群由本项目在 [span.py](../../Tools/game/last_service/span.py)、[apparitions.py](../../Tools/game/last_service/apparitions.py) 和 [undertow.py](../../Tools/game/last_service/undertow.py) 建模。环廊远景、地面搪瓷导标、机关面模和列车窗内乘客（`assets/last_service/` 下的 `sky_concourse.png`、`sky_sidetrack.png`、`pilot_lamps.png`、`daemon_optics.png`、`stranded.png`）为本项目用 OpenAI ImageGen 原创的五张图集。[图集分区和制作说明](../../Tools/game/last_service/station_visions.md)。

异常地铁配乐《末班回线》及现场声（`assets/audio/seventh_echo/rail_*.ogg`）由本项目使用 OpenAI Sound 原创生成，经[剪辑、分层和混音](../../Tools/game/last_service/station_audio.py)制成八段立体声循环与 24 段单声道音效。普通临停沿用“第七声”的铁轨配乐。

槐荫里站内的江湾旅行社、槐荫家园、小满橘子汽水、双喜牌水壶广告画及屏蔽门安全贴（`assets/fieldwork/huaiyin_{ferry,daylight,homecoming,neighbours,sills}.png`）由本项目使用 OpenAI ImageGen 原创生成。旅行社和楼盘灯箱的局部动画由游戏着色器实时合成。

槐荫里站 7 号线的中英站名、线路图、换乘标记、站柱立牌、前后站名牌、登车方向、门号、应急设备标贴和点阵屏字版（`assets/fieldwork/huaiyin_{line7,signals,pillar,platform}.png`）由本项目使用 OpenAI ImageGen 原创生成。站台门楣、设备箱和地面排队标线按现场尺寸制作，目的地屏随实际列车状态切换。

回潮的借气人、负一层门井、灯丝心室、缝下的眼齿与钩指（`assets/inhale/{tenant,sublevel,filament_lamp,unsealed}.res`）由本项目用 `dev/bake_airless.gd`、`dev/bake_sublevel.gd`、`dev/bake_filament.gd`、`dev/bake_last_shift.gd` 构造。呼吸、牙关、逆雨、热敏纸、灯丝、地板搏动、听筒啸叫与伞骨弹开等 26 段非音乐音效由 `Tools/game/Breathe-Foley.py` 原创合成。门内的人、设施怪物和街上来客沿用本项目已有的角色与动作。
空床调拨的变形床单由 `shaders/orderly_sheet.gdshader` 实时生成，织纹复用病床铺具已有的 Fabric028。

第四天「做足准备」手机清单题图（assets/night_round/prepared.png）为本项目使用 OpenAI ImageGen 原创生成。标题与暮色街景为一体插画，进度和勾选状态由游戏实时显示。
