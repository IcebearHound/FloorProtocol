# Retro Horror FX Toolkit 1.0.1 — 简介与调用索引

Godot 4.2+ 的复古恐怖后处理组件，包含 VHS 模拟录像、PSX 像素化、CRT 显示器、CCTV 监控画面四类效果，配有 12 个预设、三档质量和多效果叠加控制器。

- 工程目录：`Build/floor-protocol/addons/retro_horror_fx/`。
- Godot 路径：`res://addons/retro_horror_fx/`。
- 安装状态：已安装；这是场景组件型 addon，无需在“插件”面板启用。
- 验证记录（2026-09-16）：55 个原包文件的 SHA-256 校验通过，Godot 4.5.1 导入与四个效果场景的无界面加载检查通过。此记录不代表实际画面或性能验证。
- 来源：[Library 完整来源目录索引](../../../../Library/AssetPack/Effects/retro-horror-fx-toolkit-1.0.1/RESOURCE_INDEX.md)。[资源库总入口](../../../../Library/RESOURCE_INDEX.md)。[工程资产集成清单](../../LIBRARY_CATALOG.md)。

## 效果入口

以下场景均在 `res://addons/retro_horror_fx/components/` 下，将所需 `.tscn` 实例化到游戏场景即可。

| 效果 | 场景 | 控制器中的 effect ID | 用途 |
|---|---|---|---|
| VHS | [retro_vhs_fx.tscn](components/retro_vhs_fx.tscn) | `vhs_analog` | 录像噪点、扫描线、磁带跟踪误差、色溢、暗角 |
| PSX | [retro_psx_fx.tscn](components/retro_psx_fx.tscn) | `psx_pixelate` | 像素化、减色、抖色、画面抖动 |
| CRT | [retro_crt_fx.tscn](components/retro_crt_fx.tscn) | `crt_display` | 弧面屏、荧光点阵、扫描线、开关机过渡 |
| CCTV | [retro_security_camera_fx.tscn](components/retro_security_camera_fx.tscn) | `security_camera` | 监控色调、干扰、畸变、标签 HUD、信号丢失 |

## 预设

| 效果 | 可用预设 |
|---|---|
| VHS | [Clean Tape](presets/vhs_clean_tape.tres)、[Worn Tape](presets/vhs_worn_tape.tres)、[Lost Signal](presets/vhs_lost_signal.tres) |
| PSX | [Soft Signal](presets/psx_soft_signal.tres)、[Survival 1998](presets/psx_survival_1998.tres)、[Crushed Palette](presets/psx_crushed_palette.tres) |
| CRT | [Arcade Glass](presets/crt_arcade_glass.tres)、[Security Monitor](presets/crt_security_monitor.tres)、[Dying Tube](presets/crt_dying_tube.tres) |
| CCTV | [Clean Feed](presets/cctv_clean_feed.tres)、[Abandoned Facility](presets/cctv_abandoned_facility.tres)、[Lost Signal](presets/cctv_lost_signal.tres) |

在 Inspector 的 `starting_preset` 中指定相应类型的 `.tres`，或在运行时调用 `apply_preset()`。`set_effect_enabled()` 控制开关，`set_parameter()` 调节参数，`set_quality()` 选择 Low/Medium/High。

```gdscript
@onready var vhs_fx: RetroVHSFX = $RetroVHSFX

func _ready() -> void:
    vhs_fx.apply_preset(load("res://addons/retro_horror_fx/presets/vhs_worn_tape.tres"))
    vhs_fx.set_parameter(&"intensity", 0.65)
```

## 目录与接口

- `components/`：四个效果场景和对应脚本。
- `core/`：[retro_fx_controller.gd](core/retro_fx_controller.gd)。挂在普通 Node 上，将多个效果组件作为直接子节点，通过 effect ID 控制参数、开关与顺序。
- `presets/`：12 个 `.tres` 和四种预设资源类型脚本。
- `shaders/`：VHS、PSX、CRT、CCTV 四个着色器。
- `docs/`：[接入指南](docs/getting-started.md)、[API](docs/api-reference.md)、[VHS](docs/vhs-effect-reference.md)、[PSX](docs/psx-effect-reference.md)、[CRT](docs/crt-effect-reference.md)、[CCTV](docs/security-camera-effect-reference.md)。

CRT 开关机可调用 `power_off()` / `power_on()`；监控画面可调用 `set_camera_labels()` / `trigger_signal_loss()`。参数范围与完整接口以对应文档为准。

## 来源与验证依据

[LICENSE.txt](LICENSE.txt) 允许合法取得者在个人和商业成品中使用、修改，无强制署名；禁止作为独立素材包、库、模板或竞品再次分发。作者的 AI 辅助制作声明见 [AI_DISCLOSURE.txt](AI_DISCLOSURE.txt)。

安装清单与文件校验见 [retro-horror-fx-install.json](../../qa/retro-horror-fx-install.json)；[Godot 导入日志](../../qa/retro-horror-fx-import.log)及 [VHS](../../qa/retro_vhs_fx-load.log)、[PSX](../../qa/retro_psx_fx-load.log)、[CRT](../../qa/retro_crt_fx-load.log)、[CCTV](../../qa/retro_security_camera_fx-load.log) 加载日志记录了本次检查。
