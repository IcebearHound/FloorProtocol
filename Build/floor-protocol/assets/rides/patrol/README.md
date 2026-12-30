# 槐荫巡警

三辆车按剧情执勤，不进玩家车库。`scripts/campaign/east_patrol.gd` 从房主的剧情时钟计算位置；`patrol_unit.gd` 负责车身、车轮、灯、碰撞和车载声源。仅在停车时阻挡行走。后续事件可以用可选的 `world.camp.patrol_at` 延续前一段行程。

| 执勤车（完整游戏） | 停靠点 x, z（米） | 场景 |
| --- | --- | --- |
| street · Frack Cruiser 91-B Aero | 60, -51.4 | D3-03 打包后从东向西，7.85 秒停在披萨店对面。到东门开始倒计时后熄灯，落锁后先向西离开。 |
| aid · Frack Enforcer | 39.1, -27.5 | 从北向南，17.95 秒停在东门北段。扶人后近光熄灭，未救则照到落锁。随后向南驶离。 |
| watch · Frack Warden | 39.1, 8.3 | D4-01 从南驶入，D4-02 核准采购路线后在人行门开放时亮常灯，D4-03 向北离开。全程无警笛。 |

完整游戏通过 `road_models.gd` 的 `Cars.path_for(Cars.DUTY[i])` 实例化原厂车型，保留车门、车轮、近景和 32–110 米的远景层。局部 **−Z 车头，+Y 朝上，轮底 y=0**。署名 **Vehicles by Bakerheit**；[本机装配](../Elva.md) 的 `coachwork/` 文件只随完整游戏使用，不上传公开仓库。

本目录的 `wail.wav`（警笛）和 `coast.wav`（引擎与滚动声）是原创单声道循环音效，分别在 82 米、42 米内随车定位。对白、广播期间只压低车声，警笛降 15 dB，车声降 9 dB。停车静音，暂停、失败或切出场景时停播。

### 未安装完整车型时

公开工程逐车使用同名 GLB：street、aid 外廓长宽高 4.24 × 2.20 × 1.58 米，watch 为 4.74 × 2.18 × 1.91 米。模型原始车头朝 +X，实例绕 Y 转 90° 后与完整车型同向。每车一张不透明网格，导入时生成网格 LOD；`shaders/patrol_finish.gdshader` 用实例参数 `circuit` 调灯、`tyres` 转动合批车轮。

来源：项目提供的 `Policecar_Finished/Policecar_{1,2,3}_Finished.fbx`，已获项目方确认可随公开工程分发。派生网格包含槐荫涂装，字样采用工程已有的 Noto Sans CJK SC。运行不需要 FBX、外部字体或 Blender。改模型时，用项目工具链的 Blender 4.5.9 LTS，在工程目录执行：

```powershell
& $blender -b --factory-startup --python-exit-code 1 -P dev/fit_patrol.py -- $Policecar_Finished
```

统一验收：`dev/qa_east_gate_party.gd` 检查进出场、重读时钟、人群净空、混音参数和换班；`dev/capture_last_order.gd` 看橱窗与两波人流；`dev/qa_east_gate.gd` 走救人、直接撤回和超时重试。实机听打包后店主的话和完整广播，落锁后沿东门听救援车驶近、驶远。第四天核对巡查消息、人行门与常灯，确认主门仍关着。
