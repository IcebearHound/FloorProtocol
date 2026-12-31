# McLaren Elva · 资源制作

游戏使用 `elva.scn`（Git LFS）、`elva.res`（商店照片）和 `shaders/elva.gdshader`。原件由项目方提供并确认优化版可随公开仓库分发；不需要把原件放进工程。它没有提供动作或声音。方向盘、两侧车门、尾翼、制动钳和四个车轮按原几何拆分。手工补上门槛、油口和翼下支撑。发动机、路噪和车门声由 `dev/elva_foley.py` 合成。

**装配坐标**：米，前进 −Z，左侧 −X。前后轴 Z 为 −1.218、1.545，轮距 1.69，滚动半径 0.337。前轴卡钳跟随转向，不随轮圈转动。车身俯仰和侧倾只给 Hull，轮胎独立贴地。灯组是实例参数，涂装和轮圈可以跨车共享。

原模型 1,742,337 个三角面。近景 155,822，按屏幕投影尺寸使用两级索引简化；32 米附近（2 米切换余量）整车换成 13,018 面的单批代理，110 米外裁去。图传、主视角各自计算远近。不要对整个车身统一降面：原文件有三块因索引上限而切开的后围面，先焊接再简化，远处才不会开裂。

## 重新制作

只改发动机时，在工程目录运行 `py -3.12 dev/elva_foley.py`，生成所有四轮车共用的 `exhaust_low.tres`（1920 rpm）和 `exhaust_boost.tres`（5280 rpm）。两段都是 24 kHz、16 位单声道、2 秒整周期。随脚本提交这两份原生资源即可，不需要重做车体。旧版 Elva 内嵌的 Low、Boost 声道在装车时也改用这两段合成音。

重做车体、路噪或车门声时，使用项目 FP14 编辑器、Python 3.12（`py -3.12 -m pip install numpy==2.3.5`）、[项目工具链](../../../../Tools/game/GodotDevelopment.md)中的 MinGW-w64 GCC 16.2.0 和 Godot 源码附带的 meshoptimizer 1.3（头文件版本 1030）。在工程目录用 PowerShell 指定原件和源码路径：

```powershell
# $mesh 指向该版本 thirdparty/meshoptimizer，$zip 为 McLaren_Elva.zip 的完整路径。
$work = New-Item -Type Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid().ToString('N')))
g++ -shared -static -O2 -DNDEBUG "$mesh/simplifier.cpp" "$mesh/allocator.cpp" "$mesh/vcacheoptimizer.cpp" -o "$work/opt.dll" '-Wl,--export-all-symbols'
py -3.12 dev/prepare_elva.py $zip "$work/opt.dll" "$work/elva.tmp"
& $Godot --path . --rendering-method forward_plus --script res://dev/bake_elva.gd -- "--source=$work/elva.tmp"
```

用图形后端同时重拍商店图。工具只处理该版 GLB 的拓扑；更换源文件须重新标定拆分与接触点。中间流和本机编译的库只用于制作，不随工程分发。

## 在游戏内装配另外 15 款车

**Vehicles by Bakerheit** · [作者主页](https://bakerheit.itch.io/)。Bakerheit Credit License 1.0 允许在完整游戏中使用；不得分发独立模型、贴图或改装数据。仓库只含工具与游戏逻辑，不含这些素材。请从作者处取得 BWC、Frack、Spagatti 的 GLB + Blend 版，在同一目录保留三个原 ZIP，不要解压到工程。单用公开源码可驾驶 Elva；缺少本地素材不会让旧车钥匙和车漆失效。

先按上节准备 `$work/opt.dll`。以下命令在游戏工程目录内运行，`$packs` 是含三个 ZIP 的目录。使用全新的中间目录，只处理游戏选中的型号。

```powershell
py -3.12 -m pip install numpy==2.3.5 Pillow==13.0.0
py -3.12 dev/prepare_coachwork.py $packs "$work/opt.dll" "$work/cars"
& $Godot --path . --rendering-method forward_plus --script res://dev/bake_coachwork.gd -- "--source=$work/cars"
```

资源按游戏坐标装配到被 Git 忽略的 `assets/rides/coachwork/`。每个型号一份 .scn 和同名 .res。只在随游戏使用时需要该目录；联机的房主与客机应装入相同的车型。修改单车时，在 Python 命令末尾加该车的车型键（如 `bwcdiligence`）。菜单名、车身包络、悬架、座位和驾驶参数统一见 `scripts/campaign/road_models.gd`。模型都有独立的玻璃与舱门、可动方向盘、四轮和稀疏远景，使用相同的漆面函数。

六款车的门内板在原始 GLB 中连着地板或侧围。重做 Cruiser 91-B Aero、Enforcer、Hearth、Homestead、Warden 和 Shū 时保留 `prepare_coachwork.py` 的门框分割；检查打开右前门后底下没有第二层盖板、Warden 后窗护网随门走、Hearth 后门向车尾滑开。Elva 为向上打开的蝶翼门。

角色接触点按米校准。`dev/qa_car_fitting.gd` 用可选员工的真实骨架，在每个驾驶位测试直行、半幅和全幅转向，在每个乘客位测试中立与两侧倾斜。握姿会先转肩，再沿方向盘圆弧移手，不拉长前臂。日志中的 hands 和 feet 是末端骨骼到目标点的残差；仍需结合实车侧面检查手指与车门的遮挡。
