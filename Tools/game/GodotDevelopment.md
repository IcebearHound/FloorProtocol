# Windows 开发引擎 · 4.9.dev.floorprotocol2.1c20993ef

本工程使用 [Godot master 的 1c20993ef 源码](https://github.com/godotengine/godot/commit/1c20993ef3873430525f437aba20de7a7996c312)，Windows x86-64。场景里仍有旧版动画库字段。该提交的[Windows CI](https://github.com/godotengine/godot/blob/1c20993ef3873430525f437aba20de7a7996c312/.github/workflows/windows_builds.yml) 中，标为 `Editor w/o deprecated code` 的 MSVC 编辑器关闭了[读取旧动画库的兼容分支](https://github.com/godotengine/godot/blob/1c20993ef3873430525f437aba20de7a7996c312/scene/animation/animation_mixer.cpp)。编辑器和发布模板都要用 `deprecated=yes`，否则地图能加载，部分角色和门却不动。

## 已有同事编好的版本

把整个 `Build/tools/godot-4.9-dev-1c20993ef-fp2/` 放到新检出目录的同一位置。仅打开工程需要 `windows-editor`；打包还需要 `windows-template`。不要把旧版的引擎缓存拷到新电脑。两个 EXE 的 `--version` 均应为 `4.9.dev.floorprotocol2.1c20993ef`。下面是首次构建方法。

## FP1 修正并发加载卡住的问题

补丁名里的 d7d1032fc 是它首次应用时的基线。当前固定的 1c20993ef 延续原文件、原补丁；两次锁涉及的 resource.h 和 resource_loader.cpp 在这两个提交之间没有变化。

主线程读取手机的任务图标时会先取加载锁，再查询资源缓存。后台载入七层场景时，资源注册完成的 `changed` 通知会反过来申请加载锁。FP1 保持注册的原子性，只把工作线程在这一段产生的通知推迟到释放缓存锁之后，也不解除资源自己已有的信号阻塞。保留手机预热和地图异步加载。

## 导出 3D 标牌时只读取材质属性

`godot-1c20993ef-shader-export.patch` 只改编辑器的着色器烘焙器，发布模板不变。导出时，Label3D 和 Sprite3D 还没进入场景树；读全局坐标会产生 `!is_inside_tree()` 错误。按烘焙器原有的材质属性表取值，保留透明度、双面、纹理过滤、广告牌和距离场字形等变体。用本节以下三份补丁一起编译编辑器。编辑器和模板要成套更新。用带 `-ReleaseBundle` 的整包导出验收：日志不得有引擎报错，包内应存在两类 Vulkan 着色器缓存。

## FP2 同时准备街区分页和图形管线

默认 Forward+ 在工作线程读每个网格时，还会等这块网格的通用图形管线都编译好。FP2 让线程提交编译任务后继续读取下一块。首次使用管线时仍须拿到有效结果，入住前的灯光和镜头预热也保留。

本工程用 `rendering/renderer/forward_plus/overlap_mesh_pipelines=true` 开启，其他工程默认关闭。Compatibility 和没有画面的专用房主不走这条渲染路径。

## 从原始源码编译

在独立的新工作目录中准备 Git、64 位 Python 3.12、PowerShell 7。项目验证使用 Python 3.12.14、SCons 4.11.1、zstandard 0.26.0、[WinLibs GCC 16.2.0 / MinGW-w64 14.0.0 UCRT POSIX SEH r3](https://github.com/brechtsanders/winlibs_mingw/releases/tag/16.2.0posix-23.1.3-14.0.0-ucrt-r3)。使用 x86_64 的 [GCC 压缩包](https://github.com/brechtsanders/winlibs_mingw/releases/download/16.2.0posix-23.1.3-14.0.0-ucrt-r3/winlibs-x86_64-posix-seh-gcc-16.2.0-mingw-w64ucrt-14.0.0-r3.zip)，在工作目录下解压出 `mingw64`。工具链要与官方 ANGLE 依赖用的线程运行库匹配。

从游戏仓库根目录打开 PowerShell，先保存仓库路径，再切换到新工作目录。依次执行，任何一步报错先停下来处理：

```powershell
$repo = (Get-Location).Path
# 将此处改为准备工具链的空目录，包含上面解压得到的 mingw64。
Set-Location 'D:/godot-build'
git init godot
git -C godot fetch --depth=1 https://github.com/godotengine/godot.git 1c20993ef3873430525f437aba20de7a7996c312
git -C godot checkout --detach FETCH_HEAD
if ((git -C godot rev-parse HEAD) -ne '1c20993ef3873430525f437aba20de7a7996c312' -or (git -C godot status --porcelain --untracked-files=no)) { throw '需要干净的指定提交' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-d7d1032fc-fp1.patch"
if ($LASTEXITCODE) { throw 'FP1 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1c20993ef-shader-export.patch"
if ($LASTEXITCODE) { throw '标牌烘焙补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1c20993ef-fp2.patch"
if ($LASTEXITCODE) { throw 'FP2 补丁不匹配' }
$env:BUILD_NAME = 'floorprotocol2'
py -3.12 -m venv engine-env
$python = (Resolve-Path engine-env/Scripts/python.exe).Path
& $python -m pip install SCons==4.11.1 zstandard==0.26.0
$env:MINGW_PREFIX = (Resolve-Path mingw64).Path
$env:Path = "$env:MINGW_PREFIX\bin;$env:Path"
Set-Location godot
& $python misc/scripts/install_accesskit.py
& $python misc/scripts/install_angle.py
& $python misc/scripts/install_d3d12_sdk_windows.py
```

编译两个目标。内存吃紧可减小 `-j` 后面的并行数。

```powershell
$common = 'platform=windows','arch=x86_64','use_mingw=yes','deprecated=yes','angle=yes','d3d12=yes','accesskit=yes','use_static_cpp=yes','extra_suffix=w64v14'
& $python -m SCons @common target=editor windows_subsystem=console -j6
& $python -m SCons @common target=template_release -j5
```

## 放到游戏仓库并检查

在游戏仓库新建 `Build/tools/godot-4.9-dev-1c20993ef-fp2/`，下表右列以此为起点。把引擎的 `LICENSE.txt` 和 `COPYRIGHT.txt` 一并保留。编译产物留在本地。

| 引擎源码 `bin/` 中的文件 | 目标文件 |
|---|---|
| `godot.windows.editor.x86_64.w64v14.exe` | `windows-editor/godot.windows.editor.x86_64.exe` |
| `godot.windows.template_release.x86_64.w64v14.exe` | `windows-template/godot.windows.template_release.x86_64.exe` |
| `godot.windows.template_release.x86_64.w64v14.console.exe` | `windows-template/godot.windows.template_release.x86_64.console.exe` |
| `D3D12Core.dll`、`d3d12SDKLayers.dll` | `windows-editor/` 和 `windows-template/` 各一份，同名 |

从游戏仓库根目录运行。首次导入会花一些时间。

```powershell
$engine = 'Build/tools/godot-4.9-dev-1c20993ef-fp2'
$editor = "$engine/windows-editor/godot.windows.editor.x86_64.exe"
& $editor --version
& "$engine/windows-template/godot.windows.template_release.x86_64.console.exe" --version
& $editor --headless --path Build/floor-protocol --import
& $editor --headless --path Build/floor-protocol --script res://dev/qa_animation_import.gd
```

动画用例应能加载并推进蝴蝶、门和人物的关键帧。还可在同一工程运行 `--headless --script res://dev/qa_loader_handoff.gd`，检查图标与地图冷读并行时资源是否复用、加载后的通知是否正常。应输出 `LOADER_HANDOFF stages=8` 和 `failures=0`。按[根目录说明](../../README.md)启动或打包。要做引擎比较，可用 `Install-GodotDevelopment.ps1 -Latest` 或 `-RunId <编号>` 在另一目录下载官方 CI 二进制；不带参数仍是历史版本 `f2547cfee`，不是本工程的编译版。

## 一条命令复查，退出即清理

在本机完成导入后，关闭游戏和编辑器，从仓库根目录运行：

```powershell
./Tools/game/Test-Game.ps1
./Tools/game/Test-Game.ps1 -Play -Renderer forward_plus
```

第一条检查 8 个动画和后台场景加载交接。第二条还会在有图形设备的桌面上从值班室入户，模拟写入失败和重试，再从新档办完第一张报修单，走到 D1-02。省略 `-Renderer` 使用 Compatibility。双显卡电脑如果想指定 Forward+ 使用的设备，可在第二条命令后加 `-GpuIndex 1`；索引从 0 起，按该机的 Vulkan 枚举顺序填写。每项测试单独使用临时存档，结束后输出结果并移除测试配置、缓存、截图和存档。

`Prepare-Game.ps1` 在安装两套新场景后复查，复查通过才移除上次生成的街区分页。失败时恢复之前的资源；如果回滚本身失败，按报错给出的目录手动恢复。
