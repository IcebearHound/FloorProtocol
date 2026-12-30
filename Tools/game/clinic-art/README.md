# 槐荫社区医院 · B01

从北街正门进，左手挂号，右手取药。推车走中间的黄线；棕色物资核验台、楼梯口内线和西药房是三个不同的操作位置。剧情只开启当前一步的交互区，西药房沿用社区柜台的营业规则。

| 楼层 | 从楼梯出来能找到什么 |
| --- | --- |
| 1F 门诊急救 | 101、102 全科和 103 注射换药在一翼，另一翼是 104 抢救、105 输液、配液污洗和 06 床留观。隔离门闩上后仍可从药房侧通口回大厅。 |
| 2F 医技保健 | 201 中医、202 针灸理疗、203 妇幼和母婴室、204 健康档案。205 采血窗与 206 检验相邻，207 超声和 208 心电在另一翼。 |
| 3F 住院护理 | 护士站面对楼梯和病廊，后接治疗室、值班室；301–304 四间双人病房各有卫生间。红椅、合影和探视分机在楼梯对面的等候区。 |

分区参考卫健委的[社区卫生服务中心用房与流线图集](https://www.nhc.gov.cn/wjw/yjzj/201407/923cc1213fd84d3b9c5d53d28025e0e7/files/1733225203706_59863.pdf#page=4)和[《社区卫生服务中心服务能力评价指南（2019 年版）》](https://www.nhc.gov.cn/jws/s2908/201904/523e5775cdba451a81ab2fbc0628d9f0/files/b7daaf53fb004668b67a7f81c6ad1138.pdf#page=10)。楼层、门牌和探视线路按游戏街区原址设计。原画、照片变体关系和提示词见 [IMAGEGEN.md](IMAGEGEN.md)。

## 改图与出件

成品在 `Build/floor-protocol/assets/clinic_2013/`。运行游戏不需要制图工具。改一扇门先改 `plan.py`：B01 局部米制，+Z 朝北街入口，+Y 朝上，朝向 1 表示从 +Z 往 +X 转 90°。楼层标高差 3.2 m。`retained` 是旧场景和任务已有实体的净空，不要再建第二份碰撞。

- `typeset.cjs` 用工程内的黑体、宋体和数字字体制作门牌、分区图、五幅叫号屏及三层接触阴影。字版变化时，必须连模型与 UV 一起出件。
- `interior.py`、`fixtures.py` 经 `forge.py` 调用相邻的 `last_service/shop.py` 和 `mill.py`，输出三层固定陈设、17 组共用部件及导入卡。不要改名 `LS_Amber`、`LS_Art_lineup`，剧情会操作这两个真实表面。
- `circulation.py` 输出 `survey.tres`，含墙段、洞口、实物、灯、席位、操作点和三角面。运行时 `clinic_navigation.gd` 在街区最终网格上只替换院内部分，接回原坡道的两个点。地坪、隔墙、静态碰撞、床位和任务目标读同一张图。
- 新增共享模型后，保持其材质名与 `clinic_fit.gd` 一致。原始 PNG 保留在资源目录，只有 `enamel.png` 和 `contact.png` 是排版生成物。不要提交临时 JSON、包缓存或 Blender 工作文件。

制图环境：Python 3.12.14（标准库）、Node.js 24.16.0、`@napi-rs/canvas` 1.2.1、Blender 4.5.9 LTS。使用工程的固定版本工具，或从 [Python](https://www.python.org/downloads/)、[Node 归档](https://nodejs.org/dist/v24.16.0/) 和 [Blender 4.5 归档](https://download.blender.org/release/Blender4.5/) 安装，将对应的 python、node、npm、blender 放在 PATH。完整取回工程字体和 Git LFS 素材后，从仓库根目录用 PowerShell 运行：

```powershell
$ink = Join-Path $env:TEMP ("b01-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $ink | Out-Null
$src = "Tools/game/clinic-art"
npm install --prefix $ink --no-package-lock --no-save "@napi-rs/canvas@1.2.1"
$env:NODE_PATH = Join-Path $ink "node_modules"
python -B "$src/plan.py" "$ink/plan.json"
node "$src/typeset.cjs" Build/floor-protocol "$ink/plan.json" $ink
blender --background --factory-startup -t 4 --python-exit-code 1 --python "$src/forge.py" -- $ink
```

## 统一验收入口

- `dev/qa_district_light.gd`：从北街经两段楼梯到新门洞、窗口和床位，检查导向、旧窗、地面及碰撞。另用一份旧楼上存档确认恢复到同层可站处。
- `dev/qa_five_day_continuous.gd`：第三天从《蓝布边》进《多敲一下》。推车、退让、看签收牌、推轮椅、关实隔离门。06 转接后到 204，先翻照片再看留言。三楼按 E 或点试音键敲 1–4 次；停手后用 A/D 或点甲乙键接通，F 能重读。退出、重进和试音都不能替人作决定。一路回到一楼，E 直接领包。
- `dev/qa_clinic_shift.gd` 与 `dev/qa_bedside_arrival.gd`：在林护士等候时另去西药房开柜台，回程按住 Q 看示范，中途松开再接续。隔离门、柜台、内线、核验台之间不可串键。保留 `qa_observation.gd` 的 04/05/07 和 `qa_bay_six.gd` 的旧存档入口。
- `dev/qa_five_day_rules.gd`、`dev/qa_five_day_world.gd`：两种接线、序号过期、试音途中保存和旧版已开始示范的接续。连续路线默认认出桂兰；环境变量 `FLOOR_PROTOCOL_CLINIC_LINE=echo` 走另一条线。
- 同一候选上补看两人联机的异步操作：一人在三楼试音，另一人不能在一楼代接；听完前不可抢答。静音看灯和点阵仍可判别。第四天办完路线事项后，打开林护士发来的窗台照片，试听的间隔和接通的回音都应与第三天一致，切走即停。两种选择的照片、叫号屏和夜间记录应各自对应。
