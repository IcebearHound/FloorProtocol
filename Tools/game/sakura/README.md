# Windows 樱花一键联机组件

先把 [Go 1.26.12 Windows amd64 ZIP](https://go.dev/dl/go1.26.12.windows-amd64.zip) 中的 `go` 目录解压为仓库的 `Build/tools/go1.26.12`。在仓库根目录执行：

```powershell
./Tools/game/sakura/Build.ps1
Build/tools/go1.26.12/bin/go.exe -C Tools/game/sakura test ./...
```

第一条命令在 `Build/tools` 生成开发预览使用的 `FloorSakura.exe`；修改组件后重新执行。正式包通过 `Tools/game/Build-Game.ps1 -ReleaseBundle` 构建，自动把同一组件放在游戏 EXE 旁、依赖许可放在 `licenses/FloorSakura/`。玩家不用安装 Go。依赖由 go.mod 和 go.sum 锁定。只分发本项目编译的组件，不分发第三方启动器。

## 运行约定

- 适配基线：[SakuraFrp Windows 启动器](https://doc.natfrp.com/launcher/usage.html) 3.2.0.2，核心 3.1.9。组件尝试连接本机 `SakuraFrpService3` 命名管道；如果服务还没运行，检查 Program Files 和 HKLM 卸载项中以 SakuraFrpLauncher 结尾的安装目录，通过 Windows 签名校验后启动 SakuraLauncher.exe。不会从当前目录或 PATH 启动同名程序。
- 使用 [启动器界面](https://launcher.natfrp.com/) 对应的 NatfrpService 消息，读取账号登录状态、节点和隧道列表；只通过 UpdateTunnel 添加或启停。该接口随启动器版本变动，不是公网 API；不依赖 Web UI、远程管理、日志、密钥或修改启动器配置。不兼容时提示检查启动器。没有安装启动器时，仍能使用此前游戏中已保存且校验通过的单条 UDP 配置。
- [节点模型和游戏服限制](https://api.natfrp.com/docs/)：只供熟人私下联机。匹配本机端口的普通 UDP 隧道不存在时，优先在无需内地认证的可用免费节点建立 `FloorProtocol_端口`，由节点分配外网端口。只撤销本次启动，保留隧道定义用于复连。已运行的隧道归玩家控制。游戏退出或输入管道关闭也会触发清理。
- 自动化测试使用私有命名管道和模拟 gRPC 服务，不访问玩家账户。大厅、手机和旧版 frpc 路径另由 `Tools/game/Test-Game.ps1 -Mapping` 验证。更换启动器版本时，用测试账户验证新建与复用，从另一网络粘贴外网地址加入，并在退房后检查隧道状态。
