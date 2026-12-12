# 小区连续铺装与集中绿化

围墙内 `Rect2(-55.2,-47.6,90.4,99.0)` 的旧草土地面改用入口相同的人行道材质。保持原有地面高差、地库和梯井开口；外部城市地面不变。12 个混凝土花池布置在中央庭院、南侧空地及住宅前后，花池内使用 PSX 森林包的松树、灌木、蕨类与草。

`sources.json` 记录 Library 原件和哈希。OBJ 网格及 FBX 原件原样复制，MTL 的作者电脑路径改为相对纹理路径。FBX 使用 Godot ufbx 导入，其 PSD 引用显式改用同包 PNG。原始 Library 不变。

重建顺序：

1. `python Tools/map-v6/install-courtyard-assets.py`
2. Godot 编辑器导入 `Build/floor-protocol`。
3. 用图形渲染器运行 `res://dev/author_courtyard.gd`。
4. 用图形渲染器运行 `res://dev/bake_courtyard_navigation.gd`。
5. 运行 `res://dev/qa_courtyard.gd`；`COURTYARD_WALK=1` 增加真实角色步行检查。
6. `Tools/map-v6/export-courtyard.ps1` 导出到 `playable-v0.9.6-courtyard`。

运行入口：`chapter_director.gd` 在基础景观、地铁和住宅装配后调用 `huaiyin_courtyard.gd`；分块加载预读同一资源并预先选用新的导航网格。
