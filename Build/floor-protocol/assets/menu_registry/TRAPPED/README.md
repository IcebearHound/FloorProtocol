# TRAPPED 主菜单场景取材

来源：`Library/AssetPack/Scene/TRAPPED_UE4_MilanDeLaet/RESOURCE_INDEX.md`，作者 Milan De Laet。原始资源库保持不变。本目录是 Godot 菜单使用的精简衍生素材，不包含 Unreal 的 UASSET、UMAP 或工程缓存。

2026-10-16 恐怖氛围强化：当前顶部保留完整灰泥外壳，取消掉渣的决定继续生效。黑霉、水渍和细颗粒沿墙顶连续蔓延，并在顶面保留局部渗漏斑；墙上水痕不等长下垂，避免整齐横带。细长分叉裂缝贴着顶面跨过转角延伸到墙面，不带厚度或悬垂几何。`AgedCeiling.res` 现在为 464 个三角形、3 个材质表面、0 个漆片，主体与墙面保持同一灰绿色；原菜单照明、窗外闪现和音效节奏保留。

2026-10-16 当前修订：取消掉渣和垂落漆片，菜单使用 `AgedCeiling.res`，仅含原密闭顶部的 80 个三角形、2 个表面。顶部材质换成与墙面相近的低对比灰绿色旧灰泥，不再读取密集剥落照片；仅有轻微低频污渍和细微法线。墙顶增加渐隐积灰层，与天花板边缘共同形成柔和衔接，不创建碰撞体或运行时特效。`build_menu_ceiling.gd` 现生成完整平整顶部，`build_trapped_menu.gd` 离线合批墙顶积灰。下文垂落漆片及纯黑顶部均为历史版本。

2026-10-16 后续调整：根据新的掉漆天花板参考，当前菜单改用 `PeelingCeiling.res`。沿用 `TrappedCeiling.res` 的密闭顶部外壳，覆盖受潮、龟裂、起皮的灰白石灰漆材质，并离线合并 537 片根部贴顶、末端卷曲垂落的薄漆皮；总计 3 个材质表面、10,820 个三角形，不增加运行时节点、碰撞或动画。`textures/ceiling_peeling_color.png` 由内置 image_gen 生成，生成提示词保存在 `ceiling_texture_prompt.txt`，来源与 SHA-256 记录在 `source_manifest.json` 的 `ceiling_finish`。用户参考照片仅作为外观指导，没有作为游戏贴图。材质在资源内保存 mipmap，降低浅角度观看时的闪烁。Forward+ 与 Compatibility 各 79 项墙顶接缝、五个视角及菜单交互回归通过；实际截图与报告在 `Tools/game/diagnostics/menu-peeling-ceiling-20261016/`。本次未出完整包。下文黑色材质是上一轮版本记录。

2026-10-16 修订 7：菜单移除暖气片及旧宽窗台，并重新生成装饰合批，旧模型不再参与渲染。天花板保留原始顶部几何，所有面统一使用原 FBX 的黑色 `Material #29 Slot #3`（RGB 0,0,0），离线提取为 `TrappedBlack.tres`。该槽在原模型上没有使用，ufbx 会丢弃，因此提取脚本直接读取 FBX 槽中的 DiffuseColor。侧窗改为一扇原尺寸窗框，光学窗洞为 0.78×1.40 米，配深色潮湿窗套、厚窗台、破玻璃与歪斜下挡条。下文三扇大窗、灰色顶部及暖气片的说明是历史记录。

已采用：旧铁椅、窗框和破损玻璃、墙上插座、遗落玩偶、碎屑、卷边墙纸碎片，以及墙纸和污损图集。卷边墙纸模型只用于地面，墙面使用紧贴表面的裂纹/剥落图层。走廊末端保留原来的封闭异常墙与退出交互，不放置实体门和门框。天花板采用原房间顶部外壳与低对比旧灰泥材质，并通过墙顶积灰渐隐衔接；窗外异象使用相机同步的外景合成。原包只有 blockout 电视 FBX，因此在本地重建 CRT 外壳、弧面屏与旋钮，正确裁取原 TV 的旧塑料纹理，避免把整个图集错误贴到方盒上。

`source_manifest.json` 记录原始路径、SHA-256、贴图缩放和法线转换。墙纸颜色/法线最大 2048，其他贴图最大 1024；DirectX 法线翻转绿色通道。污损图集离线裁切为透明小图，同时使用原有透明遮罩和法线，增加真实开裂/剥落边缘，在 Forward+ 和 Compatibility 中均可显示。CRT 扫描线只用一个小型 GPU 材质，不创建额外实时渲染视口。

原包没有明确许可文件；以上为来源记录，不代表已确认商业授权。

重建流程（使用工作区现有工具，不生成发布包）：

1. Blender 后台执行 `Tools/game/convert_trapped_menu.py`，复制选定 ASCII FBX 并转换图片。
2. Godot 4.5.1 执行 `--headless --editor --path Build/floor-protocol --import`，由原生 ufbx 导入模型。
3. 如需更新顶部原始外壳，先执行下文 `build_trapped_architecture.gd`；然后执行 `--headless --path Build/floor-protocol --script res://dev/build_menu_ceiling.gd` 生成掉漆天花板。生成材质图片已包含在源码中，不需要再次请求图像生成服务。
4. 执行 `--headless --path Build/floor-protocol --script res://dev/build_trapped_menu.gd`，重建 `scenes/night_registry_menu.tscn`。保留全部交互根节点、抽屉几何、钟表节点和灯光名称。

天花板和窗户另执行 `Tools/game/Prepare-TrappedArchitecture.py`（Python + Pillow），复制原包 `blockoutRoom.FBX`、`window.FBX`、`window2.FBX` 并无损转换灰度 `glass_basecolor.tga`。Godot 导入后，执行 `--headless --path Build/floor-protocol --script res://dev/build_trapped_architecture.gd`，离线生成 `TrappedCeiling.res`、`TrappedBlack.tres`、`TrappedWindowFrame.res`、`TrappedWindowGlass.res`。保留原始 UV 和法线。天花板选取原房间 Y≥2.999 米的顶部三角形，以同一个坐标变换保留上沿相对位置，并统一绑定原黑色槽；窗户使用一扇原尺寸窗框。原模型不含独立的天花板图片，已停用先前自制灰泥着色器。再运行 `build_trapped_menu.gd` 更新场景和装饰合批，避免残留旧暖气片网格。

参考原作的低环境光、青绿 CRT 光、暖色窗光、潮湿地坪和局部剥落。仅增加一盏不投影的 CRT 局部光，改用现有窗灯形成暖色侧光和接触阴影；环境光参数存于场景 metadata，游戏中的其他环境不受影响。

布置与静态网格合批均在离线完成；运行时不转换素材，不增加物理模拟或装饰碰撞体。相同材质/阴影策略的装饰网格在构建时合并，所有可动画的交互物件保持独立。原有主菜单后台准备、加载环位置和进入游戏流程保持原逻辑。

修订 4 修复墙体接缝：前墙外沿与走廊侧墙对齐，走廊端面藏入前墙厚度；墙顶与天花板交叠封口。相连墙体共用世界坐标三向贴图，避免局部 UV 原点造成断层。墙面污损仅离表面约 3–4 毫米，并收进边界内；移除了墙上的四块凸出卷边模型。针对性实机检查在 Forward+、Compatibility 下分别验证正常/红灯状态与四角视差。

修订 5 额外处理原墙纸基色的纵向烘焙亮度渐变：其上、下边缘原本不连续，重复采样会形成水平色带，统一 UV 仍不足以修复。`wallpaper_color_tile.png` 是菜单专用衍生图，离线去除低频纵向曝光变化并融合对边 32 像素，保留细颗粒和竖向纹理；原始转换图与资源库文件均保留。墙纸贴图启用 mipmap，减少远处纹理闪烁。

修订 6 移除走廊末端多余的 TRAPPED 门和门框，恢复原有“出口只剩下墙”的异常设定。保留 `CorridorEnd` 退出目标、出口标志及红/绿灯异常。离线构建脚本同步去除这两个放置，重建不会再添加实体门。
