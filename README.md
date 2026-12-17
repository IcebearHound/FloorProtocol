# 本层须知 · FLOOR PROTOCOL

**07 回线** · `0.11.0-dev.20261217` · 联机协议 **97**

五天值守，八人以内协作。接到来电时，先比对短信、监控和原始录音，再决定要不要开门。收集证据会影响结局，但不使用回线也能撤离。

## 在 Windows 上试玩

本机已配好引擎时，双击 **本层须知开发预览.cmd**，选择「开始调查」。开发存档和正式存档分开。联机时请使用同一提交的工程。点值班桌上的电话创建或加入房间。

在七楼值班室，点标题旁的「夜班」印章查看交班备忘。按 **V** 环顾房间，用鼠标指向物件或按方向键选中它。签条下方写着能做什么，点签条、点物件或按 **Enter** 都行。按 **Esc** 逐层返回。

在正面雨窗上移动鼠标可以擦开雾气。点玻璃或按 **E**，试着敲三下，最后一下稍微隔久一点。再按 **V**，去敲右边的 **07 号门**，听听两边的回声有什么不同。

在街上按住 **Shift** 跑，或在「操作」里开启「点按切换奔跑」。**Tab** 拿手机，**B** 翻背包。停下脚步时，听听背后有没有人比你多走了一步。

首次从 GitHub 获取工程：

1. 安装 Git 和 [Git LFS](https://git-lfs.com/)，登录有权访问此私有仓库的 GitHub 账号。用以下命令克隆，确保取回大文件。

   ```powershell
   git lfs install
   git clone https://github.com/IcebearHound/FloorProtocol.git
   cd FloorProtocol
   git lfs pull
   ```

2. 把同版编辑器放到 `Build/tools/godot-4.9-dev-d7d1032fc-fp1/`。本工程使用 [Godot 4.9.dev.d7d1032fc 源码](https://github.com/godotengine/godot/commit/d7d1032fc6fa5c47be38441704dcbcc6fbad22fc)编译，保留旧动画库兼容支持，含 FP1 开局异步加载修正。可从团队已有环境复制整个目录，或按[引擎编译与检查](Tools/game/GodotDevelopment.md)准备。
3. 双击 **打开本层须知工程.cmd**，等待首次资源导入完成，再用开发预览启动。地图和地铁场景分别用根目录的两个编辑入口打开。

[操作、剧情与回归检查](Build/floor-protocol/回线开发版.md) · [工程配置](Build/floor-protocol/project.godot) · [素材来源与许可](Build/floor-protocol/ASSET_CREDITS.md)

## 开发与导出

工程根目录是 `Build/floor-protocol/`，入口场景是 `scenes/startup.tscn`。请保留 `.uid`、`.import`、场景包和项目内的转换资源。仓库只收录游戏工程使用的资源，不含独立素材库、引擎、个人存档、旧试玩包或本机验收目录。第三方素材仅限授权项目使用，勿公开仓库或单独分发素材。

编辑器和 Windows 发布模板都应报告 `4.9.dev.floorprotocol1.d7d1032fc`。不要用官方 CI 标为 `Editor w/o deprecated code` 的编辑器替换，它关闭了旧动画兼容支持。更换引擎后先运行 `res://dev/qa_animation_import.gd`，确认原有 8 个动作都能播放。

仅运行源码不需要导出模板。更改地图或准备发布时，关闭游戏和编辑器后，在有 GPU 的 Windows 环境运行 `Tools/game/Prepare-Game.ps1` 重建两种渲染后端的预处理资源。完整导出使用 `Tools/game/Build-Game.ps1`，另需 Python 3 和同次构建的发布模板 `Build/tools/godot-4.9-dev-d7d1032fc-fp1/windows-template/godot.windows.template_release.x86_64.exe`。选择新的输出目录，不覆盖已有发布物。
