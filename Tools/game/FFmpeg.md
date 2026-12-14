# 重建 Windows 电视解码插件

仅在更新插件或引擎接口时操作。正常启动使用仓库中已编译的两个 DLL。Godot 4.9 的 Windows CI 编辑器关闭了弃用接口，旧版绑定会在注册视频类之前就退出。这里使用 4.8 绑定的新版接口，调试、发布均以 `deprecated=no` 编译。

在空目录下准备以下源码和 SDK，不在游戏目录内构建：

- [EIRTeam.FFmpeg](https://github.com/EIRTeam/EIRTeam.FFmpeg/tree/84ea333cb6b836b3a8951a70830b836d18c893d1) 解压到 `ff`。
- [godot-cpp](https://github.com/godotengine/godot-cpp/tree/7d69bf214ce5f4bd2a75ce9047f606bdd536e679) 解压到 `ff/gdextension_build/godot-cpp`，替代上游的旧版子模块。
- [FFmpeg N-111611 Windows LGPL SDK](https://github.com/EIRTeam/FFmpeg-Builds/releases/download/autobuild-2023-07-24-08-52/ffmpeg-N-111611-g5b11ee9429-win64-lgpl-godot.tar.xz) 解压到 `media`，该目录应直接包含 bin、include、lib。

在 ff/video_decoder.h 删除未使用的 `#include <godot_cpp/core/mutex_lock.hpp>`。在 ff/gdextension_build/sync_compat.h 中把 Mutex 别名改为 `using Mutex = godot::CoreBind::Mutex;`。不改 Semaphore。

使用 PowerShell 7，Python 3.12、SCons 4.9.1、MSYS2 MinGW64 GCC 16.1。把 MinGW64 的 bin 放在 PATH 最前面。为静态 C++ 运行时选项提供同名导入库，以免链接到其他版本的静态编解码库。

```powershell
$root = (Get-Location).Path
foreach ($lib in Get-ChildItem media/lib -Filter '*.dll.a') {
    Copy-Item -LiteralPath $lib.FullName -Destination ($lib.FullName -replace '\.dll\.a$', '.a')
}
'{"enabled_classes":["FileAccess","Image","ImageTexture","Mutex","OS","RDShaderFile","RDShaderSource","RDShaderSPIRV","RDTextureFormat","RDTextureView","RDUniform","RefCounted","RenderingDevice","RenderingServer","ResourceFormatLoader","ResourceLoader","Resource","Semaphore","Texture2DRD","VideoStreamPlayback","VideoStream","WeakRef","Time","Engine","RDPipelineSpecializationConstant"]}' | Set-Content video.json -Encoding utf8
Push-Location ff/gdextension_build
try {
    foreach ($target in 'template_debug','template_release') {
        python -m SCons platform=windows target=$target use_mingw=yes arch=x86_64 debug_symbols=no api_version=4.8 deprecated=no build_profile="$root/video.json" ffmpeg_path="$root/media" -j5
        if ($LASTEXITCODE) { throw "Build failed: $target" }
    }
} finally { Pop-Location }
```

从 ff/gdextension_build/build/addons/ffmpeg/win64 仅取两个 libgdffmpeg DLL。在隔离工程确认仍动态引用原有的 avcodec-60、avformat-60、avutil-58、swresample-4、swscale-7，再将两个插件 DLL 放进 addons/ffmpeg/win64。保留原有解码库及其许可证。

在有图形输出的窗口运行 `res://dev/qa_archive_video.tscn`。用相同的场景在原生发布模板的测试入口验证发布 DLL。分别检查 Forward+ 和 Compatibility 下的五段实际画面、拖动进度、松手续播和退出电视。输出目录由 FLOOR_PROTOCOL_QA_DIR 指定，应预先创建。日志须无引擎或脚本错误，且以 TV_END 的 failures=0 结束。
