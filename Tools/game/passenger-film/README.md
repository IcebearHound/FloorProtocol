# SAFE-07 车载《入住须知》

从仓库根目录运行 `./Tools/game/Start-MetroPreview.ps1 -Stage Arrival`。预览从最后一名乘客过闸开始，用临时存档完成 E-02 到站交接。等转运回执盖章，就能看到《入住须知》。看完或连续按住空格 1 秒跳过，车门对着接待台打开。松开或切出窗口会清空进度；从回执镜头切到车载影片后，要松开再按才能跳过下一段。想从站台上车，去掉 `-Stage Arrival`。

## 正式发布时检查交接

- `-Stage Arrival -Check` 无窗口跑到接待台前，核对过闸回执、存档、随身手机、物资保管凭据和车厢退出。无窗口服务器不创建播放器。
- `-Stage Arrival -CheckViews` 要用工程锁定的 Godot 编辑器和独占渲染环境。检查回执镜头末尾已闭门、影片推进、关卡时钟停在落地时刻、放映结束后才恢复操作。日志 `ARRIVAL_FILM` 中 `lead_ms` 从提交交接算到开映，`max_frame_ms` 是播放时最长的帧间隔，分别须低于 4000 和 1000 毫秒。
- `-Stage Arrival -CheckSkip` 在放映约一秒后按下空格，检查长按满一秒才跳过。接待区就绪且街区清理完毕才开门。日志中的 `after_skip_ms` 包括收拢车门、剩余清理和开门动画。
- 单独检查焦点、跳过、断开、无片提示和非列车转场：用同一编辑器在独立的测试配置目录运行 `--path Build/floor-protocol --windowed --audio-driver Dummy --script res://dev/qa_safe07_film.gd -- --full-reel`。去掉 `--full-reel` 可只查控制。成功输出 `SAFE07_FILM_OK`。

`scripts/campaign/safe07_film.gd` 只负责画面、声音和本机操作。名单、床位、伤情和物资仍由章节在到站时一次交接。加载器先让旧街区退出物理世界，放映时再逐帧释放旧节点。视频自带字幕，单独看时餐票号码打码。

在同一趟放映中对照：

- 10 秒的车窗只有隧道灯经过；26.8 秒陈医生背后的隔离区只有空床和点滴。
- 44 秒从下铺看向寝室门。游戏在配餐台的两张票和 45.25 秒床边的 13 号早餐票上印同一个本局腕带号。到第 1094 帧为止，被沿和对床都应空着，没有探头、手指、吸气或耳语。
- 第 1095 帧（45.625 秒）她第一次入画，已经在朝镜头扑。餐票随即掉落，1099 帧撞到眼前，46.12 秒眼白消失。中间没有停顿、第二次起扑或悬空的票号。黑场之后才回到晚安卡。帧号从 0 算起。

## 重制短片

游戏只需要 `Build/floor-protocol/assets/five-day/arrival/safe07.ogv` 和工程内的脚本。重制时使用工程字体、原始分镜、`voice/` 中的八段干声和以下素材，安装依赖后可以完全离线制作。

- `plates/intake.wav`：OpenAI Sound 制作的近场吸气声，转为 48 kHz 单声道 PCM16。
- `assets/night_round/`：`room_knock`、`room_answer`、`room_extra`、`drawer_catch`、`paper_throat` 的 WAV。
- `assets/audio/`：`attack_breath.wav`、`attack_hit.wav`、`cloth.wav` 和 `through_wall/wire.ogg`。

在已拉取 Git LFS 资源的工程根目录，使用 Windows x64、Node.js 24.16.0、Python 3.10.20 和下面锁定的包。FFmpeg 7.1 沿用 `Prepare-CGMedia.ps1` 的工具版本。示例把制作依赖和混音放在独立临时目录，不写入游戏。若启动器找不到 `py -3.10`，用 `py -0p` 列出本机解释器，将 `py -3.10` 换成 `& "3.10.20 的 python.exe 完整路径"`。

```powershell
$tool = (Resolve-Path Tools/game/passenger-film).Path
$game = (Resolve-Path Build/floor-protocol).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ('safe07-film-' + [guid]::NewGuid().ToString('N'))
py -3.10 -m venv "$work/py"
$python = "$work/py/Scripts/python.exe"
& $python -m pip install --only-binary=:all: numpy==1.26.4 imageio-ffmpeg==0.6.0
$ff = & $python -c "import imageio_ffmpeg;print(imageio_ffmpeg.get_ffmpeg_exe())"
npm install --prefix $work --no-audit --no-fund --no-save '@napi-rs/canvas@1.2.1'
$env:NODE_PATH = "$work/node_modules"
& $python "$tool/mix.py" $ff "$tool/voice" "$work/mix.wav" --project $game
if ($LASTEXITCODE -ne 0) { throw 'Check the last take and caption timing.' }
node "$tool/bake.cjs" $game $ff "$work/mix.wav"
```

`press.cjs` 和 `cast.cjs` 提供制版、人物和字体，`commute.cjs`、`ward.cjs` 分别画车程与入住。`visitor.cjs` 画柜门下的手指和取票的手。寝室段沿用同一套二维绘制工具：`bedside.cjs` 管机位、被子和票据，`lunge.cjs` 按景深投影肩、肘、腕和头部，`mask.cjs` 逐帧画眼睑、虹膜、下颌和发束。可用 `node "$tool/bake.cjs" $game --frame 1099 "$work/check.png"` 单看撞击帧。

`cut.json` 按镜头记录帧数、旁白起点（秒）和字幕切点（镜头内秒）。末镜的 `insert` 是卧室镜头的帧区间（含起、不含止），`launch` 是乘客和扑袭音效同时出现的第一帧，`contact` 是撞击。三项共用末镜起点计帧，画面和混音同时读取。改时长时把烘焙输出的总帧、配餐起帧和配餐帧数同步到 `safe07_film.gd`，并按票面停稳和下落的时刻更新 `BEDSIDE_TICKET`。敲门回应沿用 `safe07_knock.gd` 的停顿。

保留卧室段逐帧变化的胶片颗粒。静帧去重曾让压制后的第一帧人脸提前出现、停住一秒才继续扑。检查时看实际 OGV 的 1094–1099 帧，不能只看绘制稿。这版共 1170 帧，每帧间隔 1/24 秒。

### 只在重录时使用

`record.py` 读取工程语音清单的「车内广播」预设。模型是 `Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice`，版本 `0c0e3051f131929182e2c023b9537f8b1c68adfe`。使用独立的制作环境，以下是录音所需的额外依赖。模型只存放在工程外。

```powershell
& $python -m pip install --index-url https://download.pytorch.org/whl/cpu torch==2.6.0 torchaudio==2.6.0
& $python -m pip install qwen-tts==0.1.1 transformers==4.57.3 tokenizers==0.22.2 accelerate==1.12.0 soundfile==0.14.0 scipy==1.15.3 huggingface-hub==0.36.2 safetensors==0.8.0 numpy==1.26.4
& "$work/py/Scripts/hf.exe" download Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice --revision 0c0e3051f131929182e2c023b9537f8b1c68adfe --local-dir "$work/model"
& $python "$tool/record.py" $game "$work/model" "$work/recording" --lines 2
```

使用支持 BF16 的 NVIDIA 显卡时，先按上面步骤装好语音依赖，再用以下命令切换至 CUDA 12.8 版。录音前至少留出 5.5 GiB 空闲显存。

```powershell
& $python -m pip install --extra-index-url https://download.pytorch.org/whl/cu128 torch==2.7.1+cu128 torchaudio==2.7.1+cu128 sympy==1.14.0
& $python "$tool/record.py" $game "$work/model" "$work/gpu" --device cuda:0 --lines 1 4 7
& $python "$tool/record.py" $game "$work/model" "$work/gpu" --device cuda:0 --take 1 --lines 2 3 5 6
```

按 0–7 编号重录，省略 `--lines` 则顺序录完。成片的第 0 段在 CPU 上录制，其余按上面两组选择录次。用 `--take 1` 等更换随机种子，重录同一段时选用新输出目录。选好后用 `& $ff -i "$work/recording/2.wav" -c:a flac "$tool/voice/2.flac"` 替换对应干声，再混音和烘焙。不同设备上的合成不一定逐样本相同，以提交的干声为准。
