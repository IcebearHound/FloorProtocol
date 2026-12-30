# 槐荫巡警

三辆车是路边剧情道具，不进玩家车库。共用 `scripts/campaign/east_patrol.gd`、`shaders/patrol_finish.gdshader`。局部 **+X 车头、+Y 朝上，轮底 y=0**，单位米。每车一张不透明网格，车身、车轮、字样已合批，导入时生成网格 LOD；近处另有接地阴影。灯组使用实例参数 `circuit`（红、蓝、前灯、尾灯）。

| 模型 | 外廓（长 × 宽 × 高，含后视镜和灯） | 场景 |
| --- | --- | --- |
| street.glb · 12 | 4.24 × 2.20 × 1.58 | D3-03 打包后，披萨店对面；广播转向街口时亮灯。到东门启动绞盘倒计时后熄灯。 |
| aid.glb · 16 | 4.24 × 2.20 × 1.58 | D3-04 东门北段。扶人后近光熄灭，未救则一直照到落锁。两车留到当晚休息。 |
| watch.glb · 03 | 4.74 × 2.18 × 1.91 | D4-01 至 D4-02 东门南侧。核准采购路线后，仅在人行门开放时亮常灯。 |

来源：项目提供的 `Policecar_Finished/Policecar_{1,2,3}_Finished.fbx`，已获项目方确认可随公开工程分发。派生网格包含槐荫涂装，字样采用工程已有的 Noto Sans CJK SC。运行不需要 FBX、外部字体或 Blender。改模型时，用项目工具链的 Blender 4.5.9 LTS，在工程目录执行：

```powershell
& $blender -b --factory-startup --python-exit-code 1 -P dev/fit_patrol.py -- $Policecar_Finished
```

统一验收：用 `dev/qa_east_gate_party.gd` 查过场、人群净空、落锁和换班；`dev/capture_last_order.gd` 看橱窗反光和街口两波人流；`dev/qa_east_gate.gd` 走救人、直接撤回和超时重试。第四天核对巡查消息，观察厢车与侧门，确认主门仍关着。
