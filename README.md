# 本层须知 · FLOOR PROTOCOL

**07 回线** · `0.10.0-dev.20261214` · 联机协议 **96**

五天值守，八人以内协作。接到来电时，先比对短信、监控和原始录音，再决定要不要开门。收集证据会影响结局，但不使用回线也能撤离。

## 在 Windows 上试玩

本机已配好引擎时，双击 **本层须知开发预览.cmd**，选择「开始调查」。开发存档和正式存档分开。联机时请使用同一提交的工程。点值班桌上的电话创建或加入房间。

七楼值班室里，点标题旁的「夜班」印章可以取下值守须知。按 **V** 拉远镜头，点台灯、抽屉或旧电视，按 **Esc** 逐层返回。点正面的雨窗或按 **E** 可以敲玻璃。敲完别急着走，听听窗外的节奏。

首次从 GitHub 获取工程：

1. 安装 Git 和 [Git LFS](https://git-lfs.com/)，登录有权访问此私有仓库的 GitHub 账号。用以下命令克隆，确保取回大文件。

   ```powershell
   git lfs install
   git clone https://github.com/IcebearHound/FloorProtocol.git
   cd FloorProtocol
   git lfs pull
   ```

2. 准备 [Godot 4.9.dev.gh.f2547cfee](https://github.com/godotengine/godot/actions/runs/48828007627) 的 Windows x86_64 编辑器，把编辑器和同包 DLL 放入 `Build/tools/godot-4.9-dev-f2547cfee/windows-editor/`，主程序名为 `godot.windows.editor.x86_64.exe`。已有本机开发环境时，可以直接复制这个引擎目录。
3. 双击 **打开本层须知工程.cmd**，等待首次资源导入完成，再用开发预览启动。地图和地铁场景分别用根目录的两个编辑入口打开。

[操作、剧情与回归检查](Build/floor-protocol/回线开发版.md) · [工程配置](Build/floor-protocol/project.godot) · [素材来源与许可](Build/floor-protocol/ASSET_CREDITS.md)

## 开发与导出

工程根目录是 `Build/floor-protocol/`，入口场景是 `scenes/startup.tscn`。请保留 `.uid`、`.import`、场景包和项目内的转换资源。仓库只收录游戏工程使用的资源，不含独立素材库、引擎、个人存档、旧试玩包或本机验收目录。第三方素材仅限授权项目使用，勿公开仓库或单独分发素材。

仅运行源码不需要导出模板。更改地图或准备发布时，关闭游戏和编辑器后，在有 GPU 的 Windows 环境运行 `Tools/game/Prepare-Game.ps1` 重建两种渲染后端的预处理资源。完整导出使用 `Tools/game/Build-Game.ps1`，另需 Python 3 和同次构建的发布模板 `Build/tools/godot-4.9-dev-f2547cfee/windows-template/godot.windows.template_release.x86_64.exe`。选择新的输出目录，不覆盖已有发布物。
