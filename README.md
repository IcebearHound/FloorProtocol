# 本层须知 · FLOOR PROTOCOL

**07 回线** · `0.10.0-dev.20261214` · 联机协议 **96**

五天值守，八人以内协作。接到来电时，先比对短信、监控和原始录音，再决定要不要开门。收集证据会影响结局，但不使用回线也能撤离。

## 在 Windows 上试玩

本机已配好引擎时，双击 **本层须知开发预览.cmd**，选择「开始调查」。开发存档和正式存档分开。联机时请使用同一提交的工程。点值班桌上的电话创建或加入房间。

在七楼值班室，点标题旁的「夜班」印章查看交班备忘。按 **V** 环顾房间，用鼠标指向物件或按方向键选中它。签条下方写着能做什么，点签条、点物件或按 **Enter** 都行。按 **Esc** 逐层返回。

在正面雨窗上移动鼠标可以擦开雾气。点玻璃或按 **E**，试着敲三下，最后一下稍微隔久一点。再按 **V**，去敲右边的 **07 号门**，听听两边的回声有什么不同。

首次从 GitHub 获取工程：

1. 安装 Git 和 [Git LFS](https://git-lfs.com/)，登录有权访问此私有仓库的 GitHub 账号。用以下命令克隆，确保取回大文件。

   ```powershell
   git lfs install
   git clone https://github.com/IcebearHound/FloorProtocol.git
   cd FloorProtocol
   git lfs pull
   ```

2. 已有 [Godot 4.9.dev.gh.f2547cfee](https://github.com/godotengine/godot/actions/runs/48828007627) 的本机环境，可直接复制整个 `Build/tools/godot-4.9-dev-f2547cfee/` 目录。首次安装用 [GitHub CLI](https://cli.github.com/) 登录 GitHub，再用 PowerShell 7.4 或更新版运行：

   ```powershell
   gh auth login --hostname github.com
   pwsh -NoProfile -File .\Tools\game\Install-GodotDevelopment.ps1
   ```

   脚本从同一次官方构建下载 Windows x86_64 编辑器和发布模板，校验 GitHub 提供的摘要和两个程序的版本。若构建附件已过期，请从团队已有环境复制同版目录。
3. 双击 **打开本层须知工程.cmd**，等待首次资源导入完成，再用开发预览启动。地图和地铁场景分别用根目录的两个编辑入口打开。

[操作、剧情与回归检查](Build/floor-protocol/回线开发版.md) · [工程配置](Build/floor-protocol/project.godot) · [素材来源与许可](Build/floor-protocol/ASSET_CREDITS.md)

## 开发与导出

工程根目录是 `Build/floor-protocol/`，入口场景是 `scenes/startup.tscn`。请保留 `.uid`、`.import`、场景包和项目内的转换资源。仓库只收录游戏工程使用的资源，不含独立素材库、引擎、个人存档、旧试玩包或本机验收目录。第三方素材仅限授权项目使用，勿公开仓库或单独分发素材。

测试引擎更新时，给安装命令加 `-Latest` 可选择 Godot 官方 master 最近一次成功的 4.9 开发构建，或用 `-RunId 49316925877` 指定构建。引擎按提交分目录安装，不覆盖旧版，也不切换工程入口。新版动画库格式有变，请只在已转换场景并独立准备缓存的测试环境运行，勿用新编辑器直接导入当前工作目录。

仅运行源码不需要导出模板。更改地图或准备发布时，关闭游戏和编辑器后，在有 GPU 的 Windows 环境运行 `Tools/game/Prepare-Game.ps1` 重建两种渲染后端的预处理资源。完整导出使用 `Tools/game/Build-Game.ps1`，另需 Python 3 和同次构建的发布模板 `Build/tools/godot-4.9-dev-f2547cfee/windows-template/godot.windows.template_release.x86_64.exe`。选择新的输出目录，不覆盖已有发布物。
