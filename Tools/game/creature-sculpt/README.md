# 异常住客 · 造型源文件

游戏直接加载 `Build/floor-protocol/assets/plus_one/` 下的三套模型：`remnants.glb` 用于回潮与多一位，`contact.glb` 用于末班车的六种受击特写，`reflections.glb` 用于分机 101、浅水桥和退件纸袖。在 Blender 里查看时单独显示一个子物体，各部件的原点就是游戏里的动作支点。下颌、唾丝、露齿、头发重力和抓握由材质在运行时驱动。

## 改模型

1. 使用 **Blender 4.5.9 LTS**（含 Python、NumPy）。从 [Blender 4.5 官方归档](https://download.blender.org/release/Blender4.5/) 解压 Windows x64 便携版至 `Build/tools/blender-4.5.9-windows-x64`。
2. 取 Blender Studio [Human Base Meshes 1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip) 里的 `human_base_meshes_bundle.blend`。原始成人头部、牙列、手、躯干、肋骨和颈椎来自该版本的 CC0 解剖参考（Dan Ulrich、Paul Kotelevets）。角色造型、夸张变形、发束、服装、缝线、异物和着色为本项目制作。只导出修改后的几何，不带原资产库、驱动或链接。
3. 在仓库根目录运行下面的命令。将 `.blend` 路径换成本地解压路径。默认写入三套成品；需要单独改一套时，在路径之后加 `remnants`、`contact` 或 `reflections`。保留工程同名的 `.glb.import`，不要再对其烘光照 UV。

```powershell
& ./Build/tools/blender-4.5.9-windows-x64/blender.exe --background --factory-startup --disable-autoexec --python-exit-code 2 --python ./Tools/game/creature-sculpt/cast.py -- 'E:/GameDevelop/Library/AssetPack/character/Blender-Studio-1.4.1/human_base_meshes_bundle.blend'
```

## 部件与支点

- `portrait.py`：沿口腔边界拆出活动下颌，眼睑沿面部网格缝合。搭肩客口中眼的中心在头颅局部坐标 `(0, -79, 80) mm`，对应 `visitor_cast.gd` 的 `MOUTH`。
- `remains.py`：背囊、肋弓和分离的弯颈。颈根是原点，未拉伸时沿 +Y 到 270 mm。
- `hand.py`：手掌、虎口和五指共用连续网格，指甲跟随末节。UV2.x 还原出的指序取最近整数，余下的四分之一格存手掌到指根的混合权重。正手沿 +Y，抓脸、袖口和打印出的手沿 −Y。转向在 `extra_hand.gdshader` 内完成，不改变手腕挂点。
- `tailor.py`、`underseal.py`：衣片、滚边、扎带及值班员面罩下的活动器官。
- `clay.py`：右手坐标、+Y 向上、+Z 朝人，导出时毫米转米。颜色为线性顶点色。UV、UV2.x 是第二姿态相对静态网格的三轴偏移（手掌改存指根和指序），UV2.y 标记皮肤、角质、织物等表面类型。材质见 `shaders/resident_dermis.gdshader` 与 `shaders/extra_hand.gdshader`。

## 末班车的面模

- `splints.py`：每个颅骨配一个同名 `Shell`，如 `Bride` 与 `BrideShell`。壳的 UV 是印花坐标，UV2.x 的 0.25、0.75 分别表示左右铰链，UV2.y 区分印花、断面、金属和线。四张脸沿用 `night_stock.gd` 的 Face、Mask 图集。左右开启量在 `night_fracture.gdshader` 里独立控制。
- `pressure.py`：`Papilla` 固定在七鳃鳗齿根，`Grinder` 可在其中旋转、前伸；`Damper` 的父物体是炉膛的活动风门 `iris`。
- `scripts/campaign/night_clinch.gd`：颈部和披挂尺寸对应 [末班接应模型](../last_service/) 的局部坐标。改动列车原模型时，同步看 `NECK`、`CLOTH` 以及风门的位置。统一验收入口 `dev/qa_night_views.gd`，每处相邻的 `-near`、`-contact` 视图分别看原型和受击姿态。

## 门后和车窗里的住客

- `operator101.py`：`Caller` 的原点在门槛中央。话筒和卷线随下颌拉动，另一头固定在 101 胸牌下。门廊、住客共用 `wrong_extension.gd` 提供的距离；最后伸进屋的两只手仍在门框上。
- `windows.py`：`Window0..2` 从未细分的头模开始塑形。每面车窗分三组实例，每组七人。帽檐、嘴中的线和残缺的镜框是辨认三人的关键；`Cuff1..4` 的箍数对应伸出车门的四只手，`Cuff0` 是退件纸袖。
- `shaders/behind_glass.gdshaderinc`：从当前相机经门窗投射到实际网格，沿视线压缩深度，保留脸部遮挡关系。门窗用正交基，改变尺寸请改裁切区域和包围盒，不要缩放节点。`commute_window.gdshaderinc` 让人物和车身共用车门开口、水位与凝露，不需要另一台相机。统一走场看 `dev/qa_guest_street.gd` 的 Extension（hall 至 return3）与 Bridge（train、parallel）。
