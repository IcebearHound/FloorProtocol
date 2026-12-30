# McLaren Elva · 资源制作

游戏使用 `elva.scn`（Git LFS）、`elva.res`（商店照片）和 `shaders/elva.gdshader`。原件由项目方提供并确认优化版可随公开仓库分发；不需要把原件放进工程。它没有提供动作或声音。方向盘、两侧车门、尾翼、制动钳和四个车轮按原几何拆分。手工补上门槛、油口和翼下支撑。发动机、路噪和车门声由 `dev/elva_foley.py` 合成。

**装配坐标**：米，前进 −Z，左侧 −X。前后轴 Z 为 −1.218、1.545，轮距 1.69，滚动半径 0.337。前轴卡钳跟随转向，不随轮圈转动。车身俯仰和侧倾只给 Hull，轮胎独立贴地。灯组是实例参数，涂装和轮圈可以跨车共享。

原模型 1,742,337 个三角面。近景 155,822，按屏幕投影尺寸使用两级索引简化；32 米附近（2 米切换余量）整车换成 13,018 面的单批代理，110 米外裁去。图传、主视角各自计算远近。不要对整个车身统一降面：原文件有三块因索引上限而切开的后围面，先焊接再简化，远处才不会开裂。

## 重新制作

只在更改车体或拟音时需要。使用项目 FP14 编辑器、Python 3.12（`py -3.12 -m pip install numpy==2.3.5`）、[项目工具链](../../../../Tools/game/GodotDevelopment.md)中的 MinGW-w64 GCC 16.2.0 和 Godot 源码附带的 meshoptimizer 1.3（头文件版本 1030）。在工程目录用 PowerShell 指定原件和源码路径：

```powershell
# $mesh 指向该版本 thirdparty/meshoptimizer，$zip 为 McLaren_Elva.zip 的完整路径。
$work = New-Item -Type Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid().ToString('N')))
g++ -shared -static -O2 -DNDEBUG "$mesh/simplifier.cpp" "$mesh/allocator.cpp" "$mesh/vcacheoptimizer.cpp" -o "$work/opt.dll" '-Wl,--export-all-symbols'
py -3.12 dev/prepare_elva.py $zip "$work/opt.dll" "$work/elva.tmp"
& $Godot --path . --rendering-method forward_plus --script res://dev/bake_elva.gd -- "--source=$work/elva.tmp"
```

用图形后端同时重拍商店图。工具只处理该版 GLB 的拓扑；更换源文件须重新标定拆分与接触点。中间流和本机编译的库只用于制作，不随工程分发。
