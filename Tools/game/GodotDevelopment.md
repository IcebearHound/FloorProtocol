# Windows 开发引擎 · 4.9.dev.floorprotocol1.d7d1032fc

本工程使用 [Godot master 的 d7d1032fc 源码](https://github.com/godotengine/godot/commit/d7d1032fc6fa5c47be38441704dcbcc6fbad22fc)，Windows x86-64。场景里仍有旧版动画库字段。该提交的[Windows CI](https://github.com/godotengine/godot/blob/d7d1032fc6fa5c47be38441704dcbcc6fbad22fc/.github/workflows/windows_builds.yml) 中，标为 `Editor w/o deprecated code` 的 MSVC 编辑器关闭了[读取旧动画库的兼容分支](https://github.com/godotengine/godot/blob/d7d1032fc6fa5c47be38441704dcbcc6fbad22fc/scene/animation/animation_mixer.cpp)。编辑器和发布模板都要用 `deprecated=yes`，否则地图能加载，部分角色和门却不动。

## 已有同事编好的版本

把整个 `Build/tools/godot-4.9-dev-d7d1032fc-fp1/` 放到新检出目录的同一位置。仅打开工程需要 `windows-editor`；打包还需要 `windows-template`。不要把旧版的引擎缓存拷到新电脑。两个 EXE 的 `--version` 均应为 `4.9.dev.floorprotocol1.d7d1032fc`。下面是首次构建方法。

## FP1 修正并发加载卡住的问题

主线程读取手机的任务图标时会先取加载锁，再查询资源缓存。后台载入七层场景时，资源注册完成的 `changed` 通知会反过来申请加载锁。FP1 保持注册的原子性，只把工作线程在这一段产生的通知推迟到释放缓存锁之后，也不解除资源自己已有的信号阻塞。保留手机预热和地图异步加载。

## 从原始源码编译

在独立的新工作目录中准备 Git、64 位 Python 3.12、PowerShell 7。项目验证使用 Python 3.12.14、SCons 4.11.1、zstandard 0.26.0、[WinLibs GCC 16.2.0 / MinGW-w64 14.0.0 UCRT POSIX SEH r3](https://github.com/brechtsanders/winlibs_mingw/releases/tag/16.2.0posix-23.1.3-14.0.0-ucrt-r3)。使用 x86_64 的 [GCC 压缩包](https://github.com/brechtsanders/winlibs_mingw/releases/download/16.2.0posix-23.1.3-14.0.0-ucrt-r3/winlibs-x86_64-posix-seh-gcc-16.2.0-mingw-w64ucrt-14.0.0-r3.zip)，在工作目录下解压出 `mingw64`。工具链要与官方 ANGLE 依赖用的线程运行库匹配。

从游戏仓库根目录打开 PowerShell，先保存仓库路径，再切换到新工作目录。依次执行，任何一步报错先停下来处理：

```powershell
$repo = (Get-Location).Path
# 将此处改为准备工具链的空目录，包含上面解压得到的 mingw64。
Set-Location 'D:/godot-build'
git init godot
git -C godot fetch --depth=1 https://github.com/godotengine/godot.git d7d1032fc6fa5c47be38441704dcbcc6fbad22fc
git -C godot checkout --detach FETCH_HEAD
if ((git -C godot rev-parse HEAD) -ne 'd7d1032fc6fa5c47be38441704dcbcc6fbad22fc' -or (git -C godot status --porcelain --untracked-files=no)) { throw '需要干净的指定提交' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-d7d1032fc-fp1.patch"
if ($LASTEXITCODE) { throw 'FP1 补丁不匹配' }
$env:BUILD_NAME = 'floorprotocol1'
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

在游戏仓库新建 `Build/tools/godot-4.9-dev-d7d1032fc-fp1/`，下表右列以此为起点。把引擎的 `LICENSE.txt` 和 `COPYRIGHT.txt` 一并保留。编译产物留在本地。

| 引擎源码 `bin/` 中的文件 | 目标文件 |
|---|---|
| `godot.windows.editor.x86_64.w64v14.exe` | `windows-editor/godot.windows.editor.x86_64.exe` |
| `godot.windows.template_release.x86_64.w64v14.exe` | `windows-template/godot.windows.template_release.x86_64.exe` |
| `godot.windows.template_release.x86_64.w64v14.console.exe` | `windows-template/godot.windows.template_release.x86_64.console.exe` |
| `D3D12Core.dll`、`d3d12SDKLayers.dll` | `windows-editor/` 和 `windows-template/` 各一份，同名 |

从游戏仓库根目录运行。首次导入会花一些时间。

```powershell
$engine = 'Build/tools/godot-4.9-dev-d7d1032fc-fp1'
$editor = "$engine/windows-editor/godot.windows.editor.x86_64.exe"
& $editor --version
& "$engine/windows-template/godot.windows.template_release.x86_64.console.exe" --version
& $editor --headless --path Build/floor-protocol --import
& $editor --headless --path Build/floor-protocol --script res://dev/qa_animation_import.gd
```

动画用例应能加载并推进蝴蝶、门和人物的关键帧。还可在同一工程运行 `--headless --script res://dev/qa_loader_handoff.gd`，检查图标与地图冷读并行时资源是否复用、加载后的通知是否正常。应输出 `LOADER_HANDOFF stages=8` 和 `failures=0`。按[根目录说明](../../README.md)启动或打包。要做引擎比较，可用 `Install-GodotDevelopment.ps1 -Latest` 或 `-RunId <编号>` 在另一目录下载官方 CI 二进制；不带参数仍是历史版本 `f2547cfee`，不是本工程的编译版。
