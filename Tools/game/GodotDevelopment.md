# Windows 开发引擎 · 4.9.dev.floorprotocol14.1d0a6fe97

下面的构建和验收入口供[同一轮正式发布](../../AGENTS.md)汇总使用。多个模块需要相同的启动、入住或退出记录时，复用同一候选的结果。

本工程使用 [Godot master 的 1d0a6fe97 源码](https://github.com/godotengine/godot/commit/1d0a6fe97e8e19781f4915dafa6f745f795ce73e)，Windows x86-64。场景里仍有旧版动画库字段。该提交的[Windows CI](https://github.com/godotengine/godot/blob/1d0a6fe97e8e19781f4915dafa6f745f795ce73e/.github/workflows/windows_builds.yml) 中，标为 `Editor w/o deprecated code` 的 MSVC 编辑器关闭了[读取旧动画库的兼容分支](https://github.com/godotengine/godot/blob/1d0a6fe97e8e19781f4915dafa6f745f795ce73e/scene/animation/animation_mixer.cpp)。编辑器和发布模板都要用 `deprecated=yes`，否则地图能加载，部分角色和门却不动。

## 使用团队编好的版本

把整个 `Build/tools/godot-4.9-dev-1d0a6fe97-fp14/` 放到新检出目录的同一位置。仅打开工程需要 `windows-editor`；打包还需要 `windows-template`。不要把旧版的引擎缓存拷到新电脑。两个 EXE 的 `--version` 均应为 `4.9.dev.floorprotocol14.1d0a6fe97`。下面是首次构建方法。

开发快捷方式优先找 FP14。尚未安装时，交互预览可以按 FP13、FP12、FP11、FP10、FP9、FP8、FP7、FP6 的顺序回退并提示缺少的原生优化。指定编辑器、预处理、打包和正式验证不会自动回退。

## 并行加载：不再应用 FP1

手机图标预热和楼层异步加载会同时访问资源缓存。上游的 [Resource::set_path](https://github.com/godotengine/godot/blob/1d0a6fe97e8e19781f4915dafa6f745f795ce73e/core/io/resource.cpp#L79-L118) 在注册路径时已不再调用 `emit_changed()`，不会沿该回调逆序取锁。旧版的 FP1 延迟通知补丁不再需要。游戏仍然并行预热，下面的交接测试会复查两张地图的冷读、图标缓存和显式变更通知。

## 导出 3D 标牌时只读取材质属性

`godot-1c20993ef-shader-export.patch` 只改编辑器的着色器烘焙器，发布模板不变。导出时，Label3D 和 Sprite3D 还没进入场景树；读全局坐标会产生 `!is_inside_tree()` 错误。按烘焙器原有的材质属性表取值，保留透明度、双面、纹理过滤、广告牌和距离场字形等变体。标牌和 FP2 补丁沿用首次引入时的文件名。按下方顺序将全部补丁应用到锁定的提交。编辑器和模板要成套更新。用带 `-ReleaseBundle` 的整包导出验收：日志不得有引擎报错，包内应存在两类 Vulkan 着色器缓存。

## FP2 同时准备街区分页和图形管线

默认 Forward+ 在工作线程读每个网格时，还会等这块网格的通用图形管线都编译好。FP2 让线程提交编译任务后继续读取下一块。首次使用管线时仍须拿到有效结果，入住前的灯光和镜头预热也保留。

本工程用 `rendering/renderer/forward_plus/overlap_mesh_pipelines=true` 开启，其他工程默认关闭。Compatibility 和没有画面的专用房主不走这条渲染路径。

## FP3 缩短兼容模式首次入户的灯光预热

兼容模式第一次绘制一种材质时，原先会先编译颜色、深度以及两者的实例化版本，再编译当前灯光需要的程序。对只画阴影的材质，这也会编译两套完整的颜色程序。

工程用 `rendering/renderer/gl_compatibility/compile_scene_on_demand=true` 开启 FP3。没有缓存时，场景着色器先为四种绘制方式留出位置，在第一次绑定具体组合时才编译并缓存它。已有缓存照常读取。灯光数量、阴影、材质和开关预热视角保持不变。其他工程默认关闭这个选项。

桌面 OpenGL 还会把点光、聚光和局部阴影的三块缓冲区分别声明为一个 `vec4` 数组。这样驱动链接程序时不用逐项登记 128 盏灯的所有字段。CPU 仍按原来的 `std140` 布局上传，每盏灯占 7 行，每份阴影占 6 行。更新上游结构时要一起核对两个 `scene_*_inc.glsl` 中的字段顺序、步长和绑定点。

## FP4 合并室内点光与聚光的编译组合

在启用上述选项的桌面 OpenGL 上，受局部灯光照射的物体共用同一段基础光照程序。每次切换物体时都上传两种灯的实际数量，数量为零的循环不执行。不受这两种灯照射的物体仍走更短的路径，阴影附加通道不变。

用 `./Tools/game/Test-Game.ps1 -Play -Renderer gl_compatibility` 检查普通网格、批量网格的灯光切换和首次入住。每次使用独立的游戏缓存，显卡驱动自身仍可能复用编译结果。`REGISTRY_ENTRY` 以毫秒计时：

- `engine_ms`、`play_ms`、`start_ms` 分别从引擎启动、启动场景加载和点击“开始”算到首个可操作画面。`start_ms` 包含最后一次绘制，限时 180 秒。
- `room_lights_ms` 和 `entry_light_ms` 分别记录点击后室内离屏预热和切换到玩家视角的灯光绘制时间。
- `room_lights_peak_ms` 和 `entry_light_peak_ms` 记录各阶段最长的单帧等待，`room_lights_frames` 和 `entry_light_frames` 统计实际渲染帧数。GL 在加载画面下分批预热，仍完成原有 8 个完整视角后才交还控制。
- `longest_frame_ms` 与 `longest_frame` 只统计点击开始到首个可操作画面，不含之后的操作、相册和切画质。比较 `room_lights_peak`、`entry_light_peak` 的视图序号、可见和阴影绘制次数及管线增量。每段只有一次绘制前信号时，`before_draw_ms`（上次绘制后至本次绘制前）与 `draw_ms`（本次绘制前后信号之间）相加等于 `elapsed_ms`。两段都包含等待；截图耗时 `capture_ms` 已包含在内。
- `handoff_surface_compiles` 统计从准备设施（98%）到首个可操作画面新增的表面管线编译。Forward+ 在街区提交第一批表面前就请求设施灯的阴影模式，避免交接时重新扫描整张地图。
- `cache` 为空表示现场组装街区。`thermal_read` 表示加载器是否读取了热成像预处理文件。开发预览发现已校验的街区清单与静态输入不符时，会使用现场生成的热成像数据，不再上传依赖旧街区的网格。可在保留旧预处理文件的源码工程中给 `qa_registry_entry.gd` 追加 `--stale-pages` 检查这条路径。

开启 `--profile-loading` 时，`ENTRY_FRAME` 最多列出八个超过或等于 100 毫秒的慢帧，按耗时降序排列。进度 98% 的 `LOAD_SPAN entry_facility/…` 记录每次装配调用的耗时，不包括让出主线程之后的帧间等待。取消用例在服务台装好、部门家具未装时返回，再用原场景完成装配。

住宅分页索引就绪后，剩余的人物、道具和音视频由同一个线程按顺序读取，暂停或取消在文件之间生效。使用 `--profile-loading` 时，看 `LOAD_SPAN startup_media/batch` 了解整批等待时间，逐文件的 `preload …/reading` 记录工作线程用时。街区分页和热像仍单独计时。`qa_loading_cancel_steps.gd -- --prepared` 中的 `media` 阶段检查暂停、取消及重进。

## FP5 减少菜单和入住前的脚本读取

本工程用 `application/run/reuse_gdscript_source=true` 开启。运行游戏时，依赖分析和编译可能多次解析同一个脚本。解析器优先使用这次刚读入或已编译脚本持有的源码（导出后为二进制令牌），不另存一份缓存。每个调用方仍登记自己的依赖，显式从磁盘重载会重新读取文件。仅处理项目内的独立 GDScript；编辑器内编辑和默认未开启此项的其他工程沿用原路径。

用 `./Tools/game/Test-Game.ps1 -HotPaths` 检查工作线程与主线程之间的脚本复用、继承、静态引用和强制重载。

## FP6 减少兼容模式首次绘制阴影时的编译

FP4 合并了不带阴影的点光与聚光。FP6 沿用相同的桌面 OpenGL 开关，让这两种灯的阴影绘制也能共用程序。每次绘制仍只处理原来的一盏灯；点光采样立方体，聚光采样二维贴图，分别绑定不同的纹理单元。需要光照贴图或材质占用的纹理单元过多时，仍分开编译。当方向光不照射当前图层，且附加绘制不会更改透明度、模板或自定义深度时，跳过这次无贡献的绘制。阴影质量、照明范围和预热视角不变。

用 `./Tools/game/Test-Game.ps1 -Play -Renderer gl_compatibility` 验证普通网格和实例化网格。分别开关红色点光与蓝色聚光，同时打开后再逐一遮挡。切换绿色方向光照射的图层，检查三个通道及无光区域。随后用真实菜单测量首次入户。

## FP7 切换画质与退出

Forward+ 的管线键已经包含阴影采样参数，通用管线则在绘制时接收它们。工程启用 `rendering/renderer/forward_plus/cache_pipeline_specializations`，切换预设只请求缺少的组合，保留现有通用管线及其他档位。修改着色器或释放材质时仍回收旧管线。均衡与精细分别使用原来的低、中两档柔化采样，FSR 的分辨率选择独立生效。

Windows 版从主场景退出时，先保存设置和进度、发出联机离开消息，再调用 `RenderingServer.begin_shutdown()`。它等待上一帧提交完毕，停止呈现，并让尚未进入驱动的 Forward+ 管线任务直接返回。设备回收资源时仍可能触发不送屏的渲染帧。游戏把根视口从绘制列表移除，让这些帧回收主画面缓冲、FSR 历史和阴影图，不再绘制街区和监控画面。这个操作不可撤回，不用于返回菜单、切换地图或取消读档。

主场景创建前关窗，启动页直接停止呈现。首帧尚未绘制时，取消绘制回调即可退出；读取开始后，先收齐脚本、房间和清单核对任务。加载验收中的 `shutdown_save_guards:before-first-draw` 复现首帧前关窗，`registry_entry:close-during-read` 和 `registry_entry:close-during-preload` 分别覆盖读取房间与主场景预载。

## FP8 保留画面缓冲，错开管线缓存读写

Forward+ 切换各向异性过滤时只更新采样器，改变 FSR 锐化时只更新锐化参数，不丢弃颜色、深度和时域历史。实际改变渲染分辨率仍重配目标。公寓用例在主相机读取颜色目标的 RID，确认从 FSR 平衡到质量时目标随尺寸变化，调锐化或在相同分辨率回切均衡与精细时目标保持不变。

工程将 `rendering/rendering_device/pipeline_cache/query_interval` 设为 32。Vulkan 每创建 32 条管线才尝试在工作线程检查一次缓存大小，仍沿用原写入阈值。关窗后不再为晚到的网格排队预编译；若没有正在处理的缓存任务，先在后台保存不足一批的增量。最终释放设备前收齐任务，再查一次是否还需写入。设为 1 可对照原来的逐条检查。

### 同轮验收与耗时归因

`Test-Game.ps1 -Play -Renderer forward_plus` 复用首次入住流程，在公寓内切换 FSR 平衡与质量、画质均衡与精细，再立即退出。阴影用例会固定光源、分辨率和抗锯齿，对比两档画面及回切结果。同时传入 `-Loading` 时，菜单用例改在街区预载中操作设置页，不再单跑一轮空闲菜单。比较 `QUALITY_CLOSE` 中的回调、随后 12 帧的峰值和按需编译数，以及从点退出到返回桌面、释放场景树、进程结束的 `CLOSE_DESKTOP_MS`、`CLOSE_TREE_MS`、`CLOSE_PROCESS_MS`。计时前请关闭其他渲染或烘焙任务。

关窗后进程迟迟不退出时，先看同一次运行的 `CLOSE_AFTER_TREE_MS`（场景树结束到 Windows 记录的进程退出）。这段已包含在总耗时中。

- 场景树结束前：`CLOSE_TREE_MS` 后的 `spans_ms` 分出存盘、等待读取、地图和资源回收等步骤。`CLOSE_DEVICE` 对比关窗前和场景树结束时的纹理及缓冲字节数。Windows 下即使 `drain_frames` 非零，`viewport_draw_calls` 也应为零。`draw_ms` 和 `peak_draw_ms` 是这些帧从渲染前信号到渲染后信号的总耗时和峰值，包含等待时间。
- 场景树结束后：编辑器的 `CLOSE_ENGINE_CLEANUP_MS` 覆盖原生 `Main::cleanup` 主体。`CLOSE_NATIVE_MS` 依次给出读取收尾与场景树释放（Loop）、等待工作线程（Workers）、释放脚本（Scripts）、服务（Services）和显示设备（Display）。Vulkan 分批缓存生效时，Display 内另列设备同步（DeviceSync）、资源释放（DeviceFree）和管线缓存收尾（CacheTail），不可与外层相加。若隔离目录里有这一阶段更新的管线缓存，`CLOSE_PSO_STAMP` 列出场景树结束到最后写入、最后写入到进程退出的间隔。两段都不是写盘用时。
- 独立包启用 `--profile-loading` 时，`CLOSE_PROFILE` 记录游戏侧各段耗时，`CLOSE_CLOCK_UNIX_MS` 给出退出开始和最后一次渲染同步完成的系统毫秒时间戳。与本端进程退出时间配对；最后同步早于场景树结束。

独立包用 `Test-GamePlayer.py <EXE> --case menu --optics --output <新目录>`。在同一次入户里检查相册、热像以及关闭 FSR 后的低、中、高三档。看 `thermal_ready_draw_ms`（点热像到数据就绪后的首次绘制）和 `PRESET_FRAMES`（每档至少 12 帧，覆盖场景更新后的三次绘制）。与上面的 FSR 固定分辨率用例分开比较。

测同机双端用 `--case lobby --memory --output <新目录>`，不传 `--headless-host`。等待玩家进程时每约 500 毫秒向 `memory.tsv` 采一组数据。以 `unix_ms` 对齐主客机，在同一时点相加私有提交量，不把各自的峰值相加。系统提交量、限额和可用物理内存为两行共享的整机数值。容量以字节计；各进程的累计缺页包括软缺页，不能直接换算成磁盘换页量。

用同轮 `--case route` 到达设施后生成的 `transition.json` 作 `--save`。用 `--case compass` 跟随罗盘取货，`ward` 核对门窗和灯具，`stamp` 点击柜台两次核验，`counter` 验证真实双端核验、过期选择和房主持久化。每项使用不同的输出目录，均从未接待第一名来客的副本开始。

## FP9 减少首次加载和退出时的着色器开销

- `rendering/renderer/forward_plus/base_motion_vectors` 把单视图运动矢量的普通管线和通用管线放在基础组。开启 FSR2 不再同时请求光照贴图、独立镜面反射等组合。用到这些特性或多视图时仍会启用相应的着色器组。
- `rendering/renderer/forward_plus/viewport_material_filtering` 让标准材质的线性 mipmap 和各向异性线性 mipmap 共用着色器，实际采样按视口设置。在编辑器烘焙和游戏中使用相同的键。材质的原始属性、点采样、非 mipmap、ORM 和自定义着色器不改。
- `rendering/rendering_device/vulkan/defer_specialization_ir` 只为实际需要专门化的管线展开着色器，工作线程复用各自的临时空间。不同线程只读取共享的 SPIR-V。通用管线、驱动回退和设备释放流程仍保留。
- FP5 的脚本开关同时允许直接识别已确认存在的项目内独立脚本，并从已加载的非脚本资源取得类型。资源仍经原加载器读取或等待，脚本仍登记依赖并支持显式重载。

以上三个图形开关默认关闭，本工程在 `project.godot` 中开启。切换引擎后用同一版本的编辑器和模板重新预处理、导出。冷启动、画质切换与退出合用一次 `quality_close:apartment`；再用 `script_reuse`、`quality_stream` 和独立包的 `menu --optics` 检查资源复用、过滤设置和实际画面。FP8 的退出计时标记保持原名。

## FP10 分批预热公寓材质

- `rendering/renderer/forward_plus/compact_color_fallback` 默认关闭，本工程开启。精简版通用颜色着色器只处理普通光照。当前簇有贴花或反射探针、绘制需要前向 GI、平行光软阴影或面光源时，直接使用完整专用管线。透明通道不再预编译它不会写入的独立镜面与运动矢量组合。
- 开启 FP8 的并行预热后，网格和表面的预编译走低优先级队列。项目把 `threading/worker_pool/low_priority_thread_ratio` 设为 0.8，为加载界面和前台工作留出线程。FP10 的 `RenderingServer.get_pending_mesh_pipelines()` 只统计排队与编译中的网格和表面请求，不等待后台专用变体。
- 加载时先用空相机分批提交街区、室内陈设和第一人称手部，再在可取消的逐帧等待后绘制实景。`--profile-loading` 输出的 `MATERIAL_QUEUE` 记录待处理数量峰值和等待毫秒数。用同一张预处理地图分别记录首次进入、再次启动、画质切换和退出；清空游戏缓存不会清除显卡驱动缓存。

## FP11 镜头交接与显存回收

- 开启 `overlap_mesh_pipelines` 时，有通用管线可用的专用变体最多同时提交工作线程数的一半，至少一项。未排到的变体由下次可见的绘制重试。需要精确效果的材质、手部和镜头首次绘制所需的通用管线不受此限。
- 开启 `defer_specialization_ir` 时，Vulkan 不再为可特化的顶点和片元程序重复创建原始模块。没有特化常量或优化器无法处理时，仍从保留的字节码创建原始模块。临时模块在管线创建返回后释放。
- 本工程把管线缓存的增量保存门槛设为 32 MiB。Vulkan 复制缓存时若数据已增长，保留上次的完整文件，等下一次检查再写。正常退出仍会检查不足一批的新数据。
- 核显默认低档。启动时借空视口申请法线和粗糙度缓冲格式，不改变低档实景。用 `Test-GamePlayer.py <EXE> --case menu --gpu <核显序号> --optics --output <新目录>` 验证低、中、高三档。固定公寓场景中，`PRESET_FRAMES` 的 `surface` 和 `draw` 增量应均为零，整个切换过程不应出现一秒以上的长帧。

## FP12 启动读取

- Windows 独立包的 `-ReleaseBundle` 复用 Forward+ 严格重开进程。两张地图通过后，在同一套公寓中依次绘制初始过滤档和另一种采样方式（原始过滤或各向异性），把运行时生成的 3D 材质、画布和天空变体交给导出器。检查日志中的 `STARTUP_MATERIAL_FILTERS` 和 `STARTUP_MATERIALS_READY`。仅接收这次隔离预备目录的 Godot Vulkan 着色器容器（GDSC v4 / GRSC）；不复制个人缓存或显卡专属的管线数据。普通导出扫描已生成的条目优先，不写回编辑器缓存。导出核对清单中的每条 PCK 路径后清除临时目录。其他后端仍按原路径创建材质。

- 如需为源码预览生成同一批材质，先关闭游戏和编辑器，在统一预处理时运行 `pwsh -File Tools/game/Prepare-Game.ps1 -WarmPreview`。它按通常流程重建场景、菜单、启动分页和热像，默认从五日预设解析 Windows 模板；地图复查通过后，仅补齐本机 `.godot/shader_cache` 缺少的条目。无需在每次启动时运行，也不要提交或分发该目录。
- Windows 模板启用 `application/run/reuse_main_pack_readers` 后，同名独立 PCK 在游戏运行期间应保持不变。每个条目独占一个文件游标，关闭后最多保留 8 个空闲读句柄。嵌套和并行读取数量不受这个空闲上限约束。附加包挂载前清空并停用复用；分散包、加密和增量条目、指定 `--main-pack` 及编辑器均保留原读取方式。
- 命令行无窗口导入仍会扫描和导入素材，但不会恢复编辑器上次打开的住宅、楼层和街区，也不保存临时布局。交互式编辑器照常恢复标签。开发预览补导入后用 `--check-only` 单独编译主入口，避免把上次打开哪些场景当成脚本检查内容。
- 在独立开发包上运行 `Test-GamePlayer.py <EXE> --case readers --output <新目录>` 检查交错读取、字节序、越界、显式关闭、隐式回收和挂载替换。对比完整启动和重启仍用 `--case entry`；它只继承图形缓存，不继承测试存档。查看 `entry.json` 中的 `story_join_ms`、`material_waits` 和 `shadow_batches`，区分装配后的剩余脚本等待、材质队列排空和投影复用。旧版本的 `boot_service_wait_ms` 只在原日志确有此项时保留。`desktop_and_render_stop_ms` 只计停绘步骤，`close_ms` 才是请求关闭到进程结束的时间。

### 区分打包前准备与玩家首次进入

- 启动脚本图变化时同时更新菜单预读清单。统一预处理按菜单、世界、街区分页、热像的依赖顺序重建。街区索引包含门板与五金、食物两种形态和三段载具循环声；楼道装修与可复用的合并投影网格随分页保存。运行时检查投影组每个成员的几何与变换，局部变化只重算受影响的组。`STARTUP_SHADOW_INPUTS.plates` 是打包数量，`shadow_batches.prepared_batches` 是实际复用数，`prepared_meshes` 只统计再合并时用到的缓存网格。
- 街区打包时记录交互区、门轴、灯泡与开关的相对路径，并保存城市远近景两套实例数据。`STARTUP_BINDINGS` 输出各类数量。按 48 米网格归组，保留共享网格与父节点槽位；读档时优先读锚点页和存档位置附近的两页，仍按原序挂接。预读只选无脚本几何页，街区全部装好才交还控制。旧索引沿用顺序读取、现场查找。
- 值班室首次成帧后再读取剧情服务；加载期间仍可操作菜单、选卷或返回。单机住宅入口先绑定设施登记表，余下的装修、站台和监控在街区到接待区的遮挡转场内完成，并等材质队列和实景传感器就绪。联机、直接从设施继续及没有预制楼层的入口仍完整绑定。存档选择和进入共用本轮解码结果，主档与备份都要重读并比对原始字节。
- 打包时把大型父节点开头连续的纯静态子树折入同一个场景，每块仍遵循 48 个节点的原预算。`STARTUP_BAKE` 的 `folded_roots` 是减少的独立实例化入口数。`STARTUP_WALKUP_CELLS` 统计提前生成的住宅楼外立面及两级屋顶细节的实例单元。窗灯、雨水和街区原点使用每次入场独立的材质。分页时按引用只计算一次主网格、次级网格、影子网格和实例缓冲；超过预算的单个资源不拆坏。
- `STARTUP_BINDINGS` 还记录静态实体路径。单机住宅已接管加载界面后，以 4 毫秒为每批目标，把符合条件的静态碰撞体放入最终物理空间，等物理帧再交接。取消时移除，正式启用后恢复原暂停策略。脚本、移动门和传感器不提前运行。用 `STREET_SOLIDS` 查看数量、让帧次数和总时长；`MATERIAL_QUEUE stage=first_sight` 在全屏实景第一次绘制后、揭幕前检查新增请求。

### 冷启动、重启和同进程重进

- Forward+ / Vulkan 复用引擎自己的 PSO 文件。另在 `user://vulkan/floor-room-views.cache` 保存最多 8 组预热记录，只有在首个实景画面完成后才提交。只读驱动文件头判断本次启动是否有缓存，完整性和设备兼容性仍由引擎检查。档案键包含引擎构建、显卡、驱动管线 UUID、预处理输入版本、画质和视口设置。没有可用记录、设备或数据改变时完整预热八个视图。兼容模式仍用原流程；删除预热档案只会触发重新学习，不影响玩家存档。
- `--profile-loading` 的 `ROOM_VIEWS` 中，`candidate` 区分 `cold`、`disk` 和 `process`，`required` 是本轮最少实绘数，`through` 是要保存的最后繁忙视图对的终点。读到档案不等于省掉了绘制：`drawn` 和 `reused` 才是实际数量。新进程至少绘制入口两种状态，并覆盖上次仍有编译的所有房间对。专用变体变化后再观察两个安静的视图；新增网格、材质或绘制编译、队列积压、画质中途切换均保留完整绘制。
- 统一验收在双后端重做预处理，用 `dev/qa_startup_page_dependencies.gd` 验证分块及档案失效，`dev/qa_loading_cancel_steps.gd` 检查静态碰撞的取消/重入。独立包 `Test-GamePlayer.py <EXE> --case entry --output <新目录>` 从空目录启动，只把图形缓存和住户视图记录带到新进程，检查 `entry.json` 两次的 `room_views` 和 `street_solids`。`dev/qa_loading_route.gd --prepared --from-home --repeat-home` 对比同进程两次入场及各自首 90 帧；不带起点参数另测住宅、接待、设施和地铁的连续转场。
- 核显在公共脚本和手电模型就绪后，可利用剧情读取时间提交手部与手电材质。开启 `--profile-loading` 查看 `ENTRY_EQUIPMENT stage=story`；没有提前提交时仍在街区装配阶段处理。比较同机首次和重启的 `MATERIAL_QUEUE`、最长帧和首个可操作画面。管线缓存由渲染器管理，不能把首次进入成功当作所有设备和后续画质都已就绪。
- 开发预览可复用仅脚本时间戳变化的准备数据；启动卡和交互提示文案也不影响世界与热像。资源、几何脚本或布景原点改变仍需重新准备。发布阶段仍按完整输入清单验收。

## FP13 批量导入

共享贴图可能同时由变更扫描和多个场景提交。编辑器先把 UID 转成实际资源路径，再让每个路径只进入一次导入队列。不同目录里的同名纹理仍各自导入。命令行大批次只间隔输出进度；加 `--verbose` 可逐项查看，错误仍立即输出。

用 `pwsh -File Tools/game/Test-ImportQueue.ps1` 在临时工程复测：五个请求（含 UID 和重复路径）应只开始、完成两次贴图导入，并保留原 UID 和压缩设置。若旧编辑器已改写 `.import`，先核对 `qa/offline-preparation/import-recovery` 和可信源设置，恢复受影响项后再重新导入；去重不会逆转旧文件的改动。

## FP14 首次进图与重复导入

独立包沿用原来的 GDScript 二进制格式。读取时只保留符号索引和行列位置，解析器取到符号时再还原值。核对启动速度要分别记录新进程到菜单、点开始到可以操作和总时间；不要把工作移到菜单前算成提速。

Forward+ 同时开启 `overlap_mesh_pipelines` 和 `base_motion_vectors` 时，独立运动矢量通道不再为每个静物预编译运动变体。蒙皮、粒子、MultiMesh、动画材质和开始移动的物体仍然准备运动管线；需要全屏运动矢量的视图保留整套管线。用新缓存进公寓，走动、开门并切换画质，检查画面、首帧耗时和绘制阶段的临时编译数。

补导入仍会重新生成目标资源。仅当整份 `.import` 与新结果逐字节相同时才保留原文件和修改时间，避免让依赖它的地图误判过期。`Test-ImportQueue.ps1` 会验证重复导入不改时间、确有差异则写回。源文件或设置变化后仍须按原流程更新预制数据。

### 菜单预读和首入地图

启动卡只准备值班室的场景、交互、声音和菜单操作。首个可操作画面绘制后，单个脚本线程先编译存档验证器和选卷界面，媒体线程补齐现场录音。开启设置、确认退出或菜单转场时让出后台工作；点击开始则接管已有进度。选卷、继续、覆盖和蓝卷沿用同一存档命名空间、字节校验及备份规则。

- `ENTRY_CATALOG` 给出可选卷的引擎时刻与最近有效存档的场景；进入时以实际选择和重新校验的存档为准。住宅源码入口提前读取街区，分页版仍按锚点与存档位置选页。直接读设施不为其装配住宅。
- `LOAD_SPAN desk_services/scripts`（`desk_reader_span_ms`）是桌面出现后的读取跨度，含玩家操作时的暂停，不是启动等待。Forward+ 在装配街区时编译五日剧情，`ENTRY_STORY_JOIN` 只计激活前剩余的等待，不能和脚本读取总时长相加。`registry_entry` 保留首帧、入户、退出与图形缓存判据。
- 比较新建与继续，用真实渲染、空白独立用户目录及独立 `FLOOR_PROTOCOL_QA_DIR` 运行 `res://dev/qa_entry_clock.gd -- --development --five-day-dev --skip-helper-digest --profile-loading`。默认立即新建；指定 `FLOOR_PROTOCOL_CONTINUOUS_FILE` 时只使用连续验收生成的住宅存档。`--second` 和 `--backup` 分别测试第二卷及备份。`--traffic` 测连续移动和两轮设置，`--linger-ms=15000` 再停留 15 秒；另用 `--reenter`、`--exit-desk` 验证取消再进和退出。禁止以玩家目录运行。
- `Test-GamePlayer.py <EXE> --case clock --output <新目录>` 用同一独立包实走两次，第二次只继承图形缓存。加 `--save <本包路线生成的住宅检查点>` 改测选卷续档；加 `--traffic --linger-ms 15000` 分别统计操作设置和停留的帧间隔。查看 `entry.json` 中的 `engine_move_ms`（引擎启动至首步，含刻意停留）与 `click_to_move_ms`（点击至首步）。
- `ENTRY_CLOCK` 的 `start_to_play_ms` 包括打开选卷，`confirm_to_play_ms` 从选定该卷开始，`play_ms` 从加载启动场景开始。`click_to_move_ms` 另含实走确认。`actions`、`idle` 统计连续成帧间隔，不含游戏载入及人为停留之外的帧。重启只继承图形缓存，每次使用独立存档。

### 用同一倍率验收独立包

默认仍为 1×。若本轮指定 5×，给每次 `Test-GamePlayer.py` 和最后的 `Pack-GameRelease.py` 都传 `--qa-speed 5`。用新的报告目录，不复用上次进程的日志。下面的 `$player` 为原包 EXE，`$project` 为本次导出的工程，`$commit` 为完整候选提交；验收工具和外载脚本须包含同一版倍率支持。

```powershell
foreach ($case in 'boot','route','lobby') {
    py -B Tools/game/Test-GamePlayer.py $player --case $case --qa-speed 5 --project $project --output "$reports/$case"
    if ($LASTEXITCODE) { throw "$case failed" }
}
py -B Tools/game/Pack-GameRelease.py (Split-Path $player) --project $project --commit $commit --qa-speed 5 --boot "$reports/boot" --route "$reports/route" --lobby "$reports/lobby" --output $volumes
```

- 默认门禁要求 `route` 从真实菜单新开局，连续走到 `facility`。预热后从第一步起由引擎调度，检查 `route.json` 的 `qa_timing=native_5x`、`manual_game_steps=0` 和 `suspended_game_ticks=0`。单独的续档、截段或旧的手工 `accelerated` 均不算整程通过。
- `lobby` 须在同一轮看到房主记录离开和归队、客机重连并恢复位置。另跑 `carcrew`、`station`、`junction`、`menu`、`cancel`、`hand`、`cabin`、`rides` 时照用原有专用参数并追加相同倍率；`--guest-player` 指定的另一套安装也会使用相同倍率。分卷门禁仍要求原包路径和文件记录一致，跨安装互通报告另外保留。
- 外载驱动用 300 Hz、5 倍游戏时间，每个物理步仍为 1/60 游戏秒。逐端核对日志 `QA_CLOCK` 与同名进程 JSON 的 `qa_clock`：`invalid_ticks` 必须为零，`sim_seconds / (wall_us / 1000000)` 是该次观测的实际推进比，可能受性能限制。静态摆姿、渲染采样和原有控制暂停仍按各用例执行，不能视作连续实走。
- `boot` 直接启动 EXE，不加覆盖文件或探针，只在 `run.json` 记录启动参数 `--time-scale 5`，不证明 300 Hz。进程启动、磁盘读取、收发包、真实片长及退出等待按墙钟记录，不能把秒数除以五。

### 经授权后，用同一包的真实存档接续主线

中断后保留原目录。用原 EXE 和 `Test-GamePlayer.py --case route --resume <事件或阶段> --save <上一段写出的真实存档> --end <下一边界或 facility> --output <新目录>` 接续。失败点必须在该段开头实际重测通过；若失败档已越过该动作，回到同事件尚未完成该动作的暂停档。成功边界也可接续。不能用另一局、另一包、错误退出或含引擎错误的日志补段。

按实际顺序传入**每次启动**的私有记录，包括首段。下例从新工具树运行；`$project` 仍指冻结的游戏工程，`$commit` 取该工程 HEAD，外载 QA 工程可不同。`--qa-speed` 对应首段、独立启动和联机两端；接续段各自按原始参数、运行时日志和 5× 原生时钟校验。

```powershell
$chain = @("$kit/start.record", "$kit/retry.record", "$kit/finish.record")
$evidence = @((Split-Path $player), '--project', $project, '--commit', $commit,
    '--boot', "$reports/boot", '--route', "$reports/route", '--lobby', "$reports/lobby", '--route-chain') + $chain
py -B Tools/game/Pack-GameRelease.py @evidence --check-evidence
if ($LASTEXITCODE) { throw "Review the original route evidence" }
py -B Tools/game/Pack-GameRelease.py @evidence --output $volumes
```

- 每个 `<名>.record` 保留 `commit` 和 `file`（原始启动脚本绝对路径），同目录保留 `<名>.stdout`（含 `START route <commit>`、进程号、日志路径和 `PLAYER_TIMING`）。脚本中保留一行明确的 `py ... Test-GamePlayer.py ... --case route`；路径用字面值或 `$kit/`（脚本目录）。工具只读取，不执行这些脚本。
- 续档进程存活时逐字节对照隔离副本和上游原档，保留 `<名>.input.json`：`invocation` 为记录名、`game` 为提交、`process` 为游戏 PID、`verified` 为带时区的时间、`comparison` 为 `byte-for-byte`、`source` 和 `copy` 为相对脚本目录的文件路径，另记原档 `size`（字节）、`stamp`（mtime_ns）、`event` 和 `stage`。仅第一处历史接续可用精确的暂停帧时间、站位、进度及实际恢复记录交叉核实。
- `--check-evidence` 仅读证据。清单以 `routeMode=checkpoint-resumed`、`freshCampaignToFacility=false` 区分中断验收，按段列起止点、倍率、检查数、失败数、下一段重测数。总数 `routeChecks` 是各段实际通过的检查次数，含重测。安装校验、解压独立启动、ZIP 和启动器交付流程不变。原日志、脚本、存档和身份信息不进包。

#### 仅限 E-02 转接待时的已知材质查询错误

默认仍拒绝任何引擎错误。若发布负责人已判定该次转场问题不阻断通关，在上述两次调用中明确追加 `--accept-intake-material "$kit/<名>.record"`，只能指定链内跨越 E-02 → intake 的一段。保留 `--checkpoints intake,morning`，在进程存活时收集：

- `<名>.stderr.intake.log`：原始 stderr，必须恰为四次 `Parameter "material" is null.` 及对应的四个材质查询位置。若另存 `<名>.stderr.final.log`，两份必须逐字节一致。
- `<名>.timing.intake.log`：首行为 `event <带时区时间> size=<stderr字节数> lastwrite=<带时区时间> live=True bytes=<stdout字节数>`，随后附当时的输出末尾，包含进入接待时末行的原文或前缀。字节位置、内容和时间必须与同一进程的转场记录吻合。

运行器仍须以码 0 退出且 `passed=false`，所有玩法断言零失败。核对原有保存、登记、诊疗、就餐、睡眠、醒后移动及进入设施。若出错段恰好到设施，原工具不复制 `transition.json`，改为核对同一局接待和清晨暂停档、设施实走及滚动存档断言，并在清单标记 `terminalProof`。清单保留 `runnerPassed=false`、原错误、查询次数和 `releaseDecision=non-blocking-intake-material`；该选项不能用于其他报错。

### 分开测夜路入口、遮挡和回程

从仓库根目录运行。`$player` 指向解压后的 `FloorProtocol.exe`，`$save` 指向 D3-03 验收存档副本。改测楼梯时，换用 D1-05 的存档，指定 `--resume D1-05 --end D2-01`。

```powershell
$reports = Join-Path $env:TEMP ("fp-night-" + [guid]::NewGuid().ToString("N"))
py -B Tools/game/Test-GamePlayer.py $player --case route --save $save --resume D3-03 --end D3-04 --scopes --output "$reports/route"
py -B Tools/game/Test-GamePlayer.py $player --case lost --profile-loading --captures --output "$reports/walk"
py -B Tools/game/Test-GamePlayer.py $player --case lostrelay --headless-host --output "$reports/pair"
```

- 按 `frame` 对齐 `frames.tsv`、`passage.tsv` 和 `viewport.tsv`。对比触发前、转入和回街的帧间隔；不能把同一个峰值移到走路途中就算解决。私景全遮挡时，`street_off=1` 对应主视口可见和阴影绘制均为零，私景仍有绘制。
- `lost_fit/piece` 记录单次装配的主线程用时，`lost_fit/finish` 是提前到达时当帧补齐的剩余工作。用 `EVIDENCE_FRAME` 定位取证帧；`evidence/readback` 是读图，`queue` 是交给后台归档，`commit` 是主线程收齐结果并更新记录，`flush` 包含切档、打开相册或退场时等待未完成任务的时间。
- `EVIDENCE_WRITE` 另记每张图的无损编码（encode_ms）、原图和核验索引落盘（archive_ms）、排队到收齐（total_ms，含维修近照写相册）及核验保存结果。对比原来同步写盘的版本时，分别看取证到回街整段最慢帧与保存总延迟；不要把后台耗时叠加到主线程，也不要只比较提交耗时。
- 用 `lost` 实走报告核对两次梯井取证：键相同，但新索引应指向本次画面，预览与磁盘解码的 RGB 像素逐点一致。`lostrelay` 双人用例检查断线重连、同伴接应和两名玩家各自的视角；无画面房主不计作双渲染性能测试。

### 复现第三天前门及维修拍照

- `./Tools/game/Test-Game.ps1 -HotPaths` 中的 `aim_candidates` 用实际碰撞体检查同一户的门框和门扇。射线先碰到猫眼感应区时，须直接命中后面的本户前门才能安装。距离、墙壁、另一户和别的门扇仍须挡住工具。
- 同组的 `print_roll` 检查快门时刻、切档、相册已满和摄像头先释放。相册和核验档案各有一份 PNG，删除相册副本不能影响核验。照片可立即预览，压缩只做一次，`evidence/roll` 单独记录写入相册和索引的开销。
- 用 `dev/qa_repair_exposure.gd` 从 D3-05 修缮前的存档复走，目标设为 D3-06。按住 R 拧紧前门固定件，再核对后门锁扣和卷帘锁罩的实景、两份原图、语音回查和退出相册后的移动。若要检查提前拍照，从装后门之前的存档开始并设置 `FLOOR_PROTOCOL_EARLY_PHOTO=1`。

## 从原始源码编译

在独立的新工作目录中准备 Git、64 位 Python 3.12、PowerShell 7。FP14 沿用 FP13 的工具链：Python 3.12.13、SCons 4.11.1、zstandard 0.26.0、[WinLibs GCC 16.2.0 / MinGW-w64 14.0.0 UCRT POSIX SEH r3](https://github.com/brechtsanders/winlibs_mingw/releases/tag/16.2.0posix-23.1.3-14.0.0-ucrt-r3)。使用 x86_64 的 [GCC 压缩包](https://github.com/brechtsanders/winlibs_mingw/releases/download/16.2.0posix-23.1.3-14.0.0-ucrt-r3/winlibs-x86_64-posix-seh-gcc-16.2.0-mingw-w64ucrt-14.0.0-r3.zip)，在工作目录下解压出 `mingw64`。工具链要与官方 ANGLE 依赖用的线程运行库匹配。

从游戏仓库根目录打开 PowerShell，先保存仓库路径，再切换到新工作目录。依次执行，任何一步报错先停下来处理：

```powershell
$repo = (Get-Location).Path
# 将此处改为准备工具链的空目录，包含上面解压得到的 mingw64。
Set-Location 'D:/godot-build'
git init godot
git -C godot fetch --depth=1 https://github.com/godotengine/godot.git 1d0a6fe97e8e19781f4915dafa6f745f795ce73e
git -C godot checkout --detach FETCH_HEAD
if ((git -C godot rev-parse HEAD) -ne '1d0a6fe97e8e19781f4915dafa6f745f795ce73e' -or (git -C godot status --porcelain --untracked-files=no)) { throw '需要干净的指定提交' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1c20993ef-shader-export.patch"
if ($LASTEXITCODE) { throw '标牌烘焙补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1c20993ef-fp2.patch"
if ($LASTEXITCODE) { throw 'FP2 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp3.patch"
if ($LASTEXITCODE) { throw 'FP3 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp4.patch"
if ($LASTEXITCODE) { throw 'FP4 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp5.patch"
if ($LASTEXITCODE) { throw 'FP5 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp6.patch"
if ($LASTEXITCODE) { throw 'FP6 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp7.patch"
if ($LASTEXITCODE) { throw 'FP7 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp8.patch"
if ($LASTEXITCODE) { throw 'FP8 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp9.patch"
if ($LASTEXITCODE) { throw 'FP9 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp10.patch"
if ($LASTEXITCODE) { throw 'FP10 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp11.patch"
if ($LASTEXITCODE) { throw 'FP11 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp12.patch"
if ($LASTEXITCODE) { throw 'FP12 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp13.patch"
if ($LASTEXITCODE) { throw 'FP13 补丁不匹配' }
git -C godot apply --unidiff-zero "$repo/Tools/game/godot-1d0a6fe97-fp14.patch"
if ($LASTEXITCODE) { throw 'FP14 补丁不匹配' }
$env:BUILD_NAME = 'floorprotocol14'
py -3.12 -m venv engine-env
$python = (Resolve-Path engine-env/Scripts/python.exe).Path
& $python -m pip install SCons==4.11.1 zstandard==0.26.0
$env:MINGW_PREFIX = (Resolve-Path mingw64).Path
$env:Path = "$env:MINGW_PREFIX\bin;$env:Path"
Set-Location godot
& $python misc/scripts/install_accesskit.py
& $python misc/scripts/install_angle.py
& $python misc/scripts/install_d3d12_sdk_windows.py
```

按顺序编译两个目标，前一个成功后再切换。两个目标共享自动生成的模块清单，不要并发编译。如果上次异常中断，先恢复并完成原目标，再切换，以免把编辑器专用模块链接进发布模板。内存吃紧可减小 `-j` 后面的并行数。

若导入报 `_image_compress_bptc_func` 为空，哪怕版本号正确，也要检查编辑器目标的 `modules/modules_enabled.gen.h` 是否定义了 `MODULE_CVTT_ENABLED`。若中断后切换过目标，使用独立干净的引擎源码树按上方步骤重建编辑器。导入失败可能在 `.godot/imported` 留下扩展名正确但实际未压缩的文件，后续导入会误用它们。使用修正后的编辑器重新导入检查列出的原图，保留原图和 `.import` 的压缩、mipmap 等设置。

```powershell
$common = 'platform=windows','arch=x86_64','use_mingw=yes','deprecated=yes','angle=yes','d3d12=yes','accesskit=yes','use_static_cpp=yes','extra_suffix=w64v14'
& $python -m SCons @common target=editor windows_subsystem=console -j6
& $python -m SCons @common target=template_release -j5
```

## 放到游戏仓库并检查

在游戏仓库新建 `Build/tools/godot-4.9-dev-1d0a6fe97-fp14/`，下表右列以此为起点。把引擎的 `LICENSE.txt` 和 `COPYRIGHT.txt` 一并保留。编译产物留在本地。

| 引擎源码 `bin/` 中的文件 | 目标文件 |
|---|---|
| `godot.windows.editor.x86_64.w64v14.exe` | `windows-editor/godot.windows.editor.x86_64.exe` |
| `godot.windows.template_release.x86_64.w64v14.exe` | `windows-template/godot.windows.template_release.x86_64.exe` |
| `godot.windows.template_release.x86_64.w64v14.console.exe` | `windows-template/godot.windows.template_release.x86_64.console.exe` |
| `D3D12Core.dll`、`d3d12SDKLayers.dll` | `windows-editor/` 和 `windows-template/` 各一份，同名 |

从游戏仓库根目录运行。首次导入会花一些时间。

```powershell
$engine = 'Build/tools/godot-4.9-dev-1d0a6fe97-fp10'
$editor = "$engine/windows-editor/godot.windows.editor.x86_64.exe"
& $editor --version
& "$engine/windows-template/godot.windows.template_release.x86_64.console.exe" --version
& $editor --headless --path Build/floor-protocol --import
& $editor --headless --path Build/floor-protocol --script res://dev/qa_animation_import.gd
```

动画用例应能加载并推进蝴蝶、门和人物的关键帧。还可在同一工程运行 `--headless --script res://dev/qa_loader_handoff.gd`，检查图标与地图冷读并行时资源是否复用、加载后的通知是否正常。应输出 `LOADER_HANDOFF stages=8` 和 `failures=0`。按[根目录说明](../../README.md)启动或打包。要做引擎比较，可用 `Install-GodotDevelopment.ps1 -Latest` 或 `-RunId <编号>` 在另一目录下载官方 CI 二进制；不带参数仍是历史版本 `f2547cfee`，不是本工程的编译版。

## 首次导入与正式导出

全新检出先拉齐 Git LFS 文件，再安装同版编辑器与发布模板。正式导出从 `Build-Game.ps1 -ReleaseBundle` 进入即可，不要求预先拷贝或生成 `.godot`。脚本先记录纹理导入设置，由 `Prepare-Game.ps1` 做一次 `--headless --editor --import`，核对纹理后再解析导出预设和版本，最后才生成场景缓存。首次导入前直接运行模板解析脚本会让主题 `night_registry.tres` 找不到 `NotoSansCJKsc-Regular.otf` 对应的 `.fontdata`。

导入失败先看 `Build/floor-protocol/qa/offline-preparation/import*.log`。若受保护的纹理设置有变化，原始设置位于同目录的 `import-recovery/`；先处理差异再重试。不要跳过导入、模板选择或纹理检查。

如果 Windows 允许创建目录联接、读取时却提示“不受信任的装入点”，请在**拥有普通本地目录和独立导入缓存的检出**中，给 `Build-Game.ps1` 或 `Prepare-Game.ps1` 加 `-CopyStageInputs`。临时盘需额外容纳一份素材、脚本和 `.godot/imported`。编辑器与模板依次使用同一份临时副本，仍按原流程重开验证；不会更改原工程的联接或系统策略。默认使用目录联接，不额外复制。

若本轮也要编译引擎，**先编完编辑器，再开始模板编译**。此时可用已经编好的同版编辑器先导入游戏，不必等模板链接结束。向 `Build-Game.ps1` 传入 `-Godot` 和 `-WaitForTemplate` 脚本块，在导入与纹理检查通过后等待本轮模板安装。脚本块失败时须抛出错误；返回后仍由原预设解析和校验模板。两个引擎目标始终串行，已有成套工具链时不传该参数。

```powershell
# $templateBuild 是本次编译并安装模板的 Start-Process -PassThru 返回值。
./Tools/game/Build-Game.ps1 -Godot $editor -ReleaseBundle -OutputExecutable ../FloorProtocol-Windows/FloorProtocol.exe -WaitForTemplate {
    $templateBuild.WaitForExit()
    if ($templateBuild.ExitCode -ne 0) { throw '发布模板未能安装' }
}
```

## 修改剧情、物品或运行时脚本后增量导出

在同一工作目录使用同一套 FP14 引擎。**首次**允许完整准备时加 `-Incremental` 建立本地基线；**后续**用 `-IncrementalOnly`，不能安全复用时只报告原因并停止，不会悄悄重烘焙。每次指定不同的新目录。

```powershell
./Tools/game/Build-Game.ps1 -ReleaseBundle -Incremental -OutputExecutable ../Base/FloorProtocol.exe
# 在同一份源码修改事件、价格或任务逻辑后
./Tools/game/Build-Game.ps1 -ReleaseBundle -IncrementalOnly -OutputExecutable ../Trial01/FloorProtocol.exe
```

- 每次自动与最近一次带开关的完整构建比较；保留原目录与工程内 `qa/offline-preparation/incremental-v1.json`。不把上次增量输出当下一次基线。旧包、截断的导出和其他检出不能补登记为基线。两种开关都不传时沿用原完整流程。
- 仅支持现有的 `data/five_day_events.json`、`data/five_day_broadcast.json` 和部分运行时脚本（包括 `item_catalog.gd`、`campaign_inventory.gd`、`five_day_rules.gd`，范围见 [LIVE](patches/incremental.py)）。JSON 不调用引擎；脚本先在原工程做 `--check-only`，再用隔离的脚本工程只导出变更的压缩 GDScript。原资源映射不变。
- 命中跳过整库导入、世界/热成像/分页生成、着色器重烘焙和整包 Godot 导出。仍须顺序复制原 PCK 的数据区、写变动和新索引，预留完整游戏空间。输出是普通独立目录，不需要玩家打补丁。沿用页面、着色器、Windows 版本检查、声明文件和联机桥构建。
- 新增、删除文件，改版本、引擎、模板、静态资产、资源引用或白名单外逻辑时，用 `-Incremental` 允许重新全量构建。脚本错误和验证错误直接失败。保留已验证的素材与文件时间，不要在导出中同时改工程；大型资产按文件元数据识别变更。不要用此模式复用手工替换过内容并保留原时间的底包或素材。
- 离线用例：`py -B Tools/game/patches/test_incremental.py -v`（模拟引擎和 PCK）。统一验收时分别修改事件和物品，检查日志仅含对应文件、脚本为 .gdc，独立运行核对两处改动，再验证静态资源变化触发严格模式拒绝。新候选照常实测，不能继承旧包验收记录。

用独立包实测事件标题和物品价格，例如：

```powershell
py -B Tools/game/Test-GamePlayer.py ../Base/FloorProtocol.exe --case catalog --expect-catalog D1-01 "周师傅修网络" flashlight 39
```

对增量包重复这条命令，换成实际改过的事件、标题、物品和价格。进程只接收两个 ID，从包内的剧情表和已编译的物品目录读取数据；两项都匹配才通过。最后再用原值核对基线。

## 正式发布的合并验收入口

在本机完成导入后，关闭游戏和编辑器，从仓库根目录运行：

```powershell
./Tools/game/Test-Game.ps1 -Play -Loading -Renderer forward_plus
```

同一轮检查 8 个动画和后台场景加载交接，并在有图形设备的桌面上从值班室入户，模拟写入失败和重试，再从新档办完第一张报修单，走到 D1-02。省略 `-Renderer` 使用 Compatibility。双显卡电脑如果想指定 Forward+ 使用的设备，可在命令后加 `-GpuIndex 1`；索引从 0 起，按该机的 Vulkan 枚举顺序填写。每项测试单独使用临时存档，结束后输出结果并移除测试配置、缓存、截图和存档。

`Prepare-Game.ps1` 在安装两套新场景后复查，复查通过才移除上次生成的街区分页。失败时恢复之前的资源；如果回滚本身失败，按报错给出的目录手动恢复。
