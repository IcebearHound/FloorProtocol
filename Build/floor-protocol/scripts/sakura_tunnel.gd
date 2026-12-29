extends RefCounted
## The host connects to the local signed launcher through FloorSakura.
## A previously configured standalone frpc remains usable without the launcher.
const Endpoint=preload("res://scripts/join_endpoint.gd")
const SETTINGS="user://sakura-frp.cfg"
const CLIENT_NAMES=["frpc.exe","frpc_windows_amd64.exe","frpc_windows_arm64.exe","frpc_windows_386.exe","frpc_windows_amd64_noupx.exe"]
const WAIT_MS=30000
const ERRORS={
	"MISSING":"请安装并登录 Windows 版樱花启动器后重试。",
	"LOGIN":"请先在樱花启动器登录，再点一键联机。",
	"SERVICE":"无法连接樱花服务，请打开最新版启动器后重试。",
	"NODE":"没有可用的免费 UDP 节点，请稍后重试。",
	"LOCATION":"无法定位房主或节点，请检查网络后重试。",
	"QUOTA":"无法创建 UDP 隧道，请检查樱花的隧道额度和节点。",
	"PROFILE":"樱花隧道已变更，请检查本机 UDP 端口后重试。",
	"START":"樱花隧道启动失败，请检查节点或剩余流量。",
	"CLOSED":"樱花隧道已关闭，可重新连接。",
	"STOP":"未确认停止，请在樱花启动器检查此房间的隧道。"
}
var executable=""
var profile=""
var phase="idle"
var message=""
var address=""
var _child={}
var _expected={}
var _deadline=0
var _buffers={}
var _bridge=false
var _port=0
var shared=false
var bridge_path=ProjectSettings.globalize_path("res://../tools/FloorSakura.exe").simplify_path() if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("FloorSakura.exe")

func load_settings():
	var config=ConfigFile.new()
	if config.load(SETTINGS)!=OK: return
	executable=str(config.get_value("local","client",""))
	profile=str(config.get_value("local","profile",""))

func configured() -> bool:
	return not executable.is_empty() and not profile.is_empty()

static func local_file(path: String) -> bool:
	return path.is_absolute_path() and path.substr(1,1)==":" and not path.contains('"') and FileAccess.file_exists(path)

static func validate(client: String,path: String,port: int) -> Dictionary:
	if not local_file(client) or client.get_file().to_lower() not in CLIENT_NAMES:
		return {"error":"请选择官方 Windows 版 frpc.exe。"}
	if not local_file(path) or path.get_extension().to_lower()!="ini":
		return {"error":"请选择本机的单隧道 INI 文件。"}
	var file=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>65536: return {"error":"无法读取配置，请重新导出单条 UDP 隧道。"}
	var section=""
	var seen={}
	var fields={}
	while not file.eof_reached():
		var line=file.get_line().trim_prefix("\ufeff").strip_edges()
		if line.is_empty() or line.begins_with("#") or line.begins_with(";"): continue
		if line.contains("{{"): return {"error":"仅支持固定地址和端口的独立配置。"}
		if line.begins_with("["):
			if not line.ends_with("]") or line.length()<3: return {"error":"INI 分段格式无效。"}
			section="server" if line=="[common]" else "tunnel"
			if seen.has(section) or line.begins_with("[range:"):
				return {"error":"请只导出本房间的一条 UDP 隧道。"}
			seen[section]=true
			continue
		var split=line.find("=")
		if section.is_empty() or split<=0: return {"error":"请选择从 SakuraFrp 导出的 INI 配置。"}
		var key=line.left(split).strip_edges().to_lower()
		if key in ["includes","plugin","plugin_local_addr","start","admin_port","webserver.port","fetch_config","local_unix_path"]:
			return {"error":"仅支持直连本机的单条 UDP 隧道。"}
		if (section=="server" and key not in ["server_addr","log_file"]) or (section=="tunnel" and key not in ["type","local_ip","local_port","remote_port"]): continue
		if fields.has(key): return {"error":"配置有重复字段，请重新导出隧道。"}
		fields[key]=line.substr(split+1).strip_edges().trim_prefix('"').trim_suffix('"')
	if fields.get("type","")!="udp": return {"error":"本游戏使用 UDP，请勿选择 TCP 或 HTTP 隧道。"}
	if fields.get("local_ip","127.0.0.1") not in ["127.0.0.1","localhost","::1"]:
		return {"error":"请把隧道的本地 IP 设为 127.0.0.1。"}
	if fields.get("local_port","")!=str(port): return {"error":"隧道的本地端口应为 %d。"%port}
	if fields.get("log_file","console")!="console": return {"error":"请将 frpc 日志输出设为 console。"}
	var host=str(fields.get("server_addr",""))
	var remote=str(fields.get("remote_port",""))
	if not remote.is_valid_int() or remote.length()>5 or int(remote)<1 or int(remote)>65535 or remote.begins_with("+"):
		return {"error":"请在隧道中指定有效的远程端口。"}
	if host.is_empty() or not (host.is_valid_ip_address() or Endpoint.valid_hostname(host)):
		return {"error":"缺少有效的 SakuraFrp 节点地址。"}
	return Endpoint.parse(host,int(remote))

func running() -> bool:
	return not _child.is_empty()

func ui_state() -> Array:
	return [phase,message,address,shared]

func button_text() -> String:
	if phase=="online": return "停止共享地址" if shared else "停止外网联机"
	if phase=="starting": return "取消连接"
	if phase=="stopping": return "正在停止…"
	return "樱花一键联机"

func one_click(port: int):
	if running(): return
	if not local_file(bridge_path):
		if configured(): start(port)
		else: stop("缺少樱花联机组件，请更新游戏。")
		return
	_port=port
	_bridge=true
	_child=OS.execute_with_pipe(bridge_path,PackedStringArray([str(port)]),false)
	if int(_child.get("pid",-1))<=0:
		_finish("无法启动樱花联机组件，请检查游戏文件。"); return
	_watch("正在匹配本机樱花启动器…")

func _watch(hint: String):
	address=""; shared=false
	_buffers={"stdio":PackedByteArray(),"stderr":PackedByteArray()}
	_deadline=Time.get_ticks_msec()+WAIT_MS
	phase="starting"; message=hint

func start(port: int):
	if running(): return
	address=""
	var parsed=validate(executable,profile,port)
	if not parsed.error.is_empty():
		stop(parsed.error); return
	# The client can also fetch unrelated tunnels from inherited environment
	# variables. Do not mix that mode with the explicitly selected INI.
	if OS.has_environment("NATFRP_TARGET") or OS.has_environment("NATFRP_TOKEN"):
		stop("检测到 frpc 环境变量，请改用手动映射。"); return
	_expected=parsed
	_child=OS.execute_with_pipe(executable,PackedStringArray(["-c",profile,"-n","--disable_log_color","--log_level","info"]),false)
	if int(_child.get("pid",-1))<=0:
		stop("无法启动 frpc，请检查客户端及运行权限。"); return
	_watch("正在连接 SakuraFrp…")

func stop(reason: String=""):
	var pid=int(_child.get("pid",-1))
	if pid>0 and OS.is_process_running(pid):
		if _bridge:
			if phase!="stopping": _child.stdio.store_8(10)
			if reason.is_empty():
				address=""; phase="stopping"; message="正在停止…"
				return
			_finish(reason); return
		var error=OS.kill(pid)
		if error!=OK and OS.is_process_running(pid):
			message="停止失败，请在本机关闭本房间的 frpc。"
			return
	_finish(reason)

func _finish(reason: String=""):
	_child={}; _buffers.clear(); _expected={}; _deadline=0
	_bridge=false; shared=false
	address=""; message=reason; phase="idle" if reason.is_empty() else "error"

func poll():
	if not running(): return
	for stream in ["stdio","stderr"]:
		# On Windows a pipe whose child has exited cannot be peeked.
		if not OS.is_process_running(_child.pid):
			if phase=="stopping": _finish()
			else: _finish(ERRORS.SERVICE if _bridge else "frpc 已退出。请检查隧道配置和节点状态。")
			return
		var pipe: FileAccess=_child[stream]
		# Bound the cost per frame. UTF-8 may split across reads.
		var count=mini(16384,pipe.get_length())
		if count<=0: continue
		var buffer: PackedByteArray=_buffers[stream]
		buffer.append_array(pipe.get_buffer(count))
		var offset=0
		for i in buffer.size():
			if buffer[i]!=10 and buffer[i]!=13: continue
			if i>offset:
				var line=buffer.slice(offset,i).get_string_from_utf8()
				if not _bridge: _line(line)
				elif stream=="stdio": _event(line)
			if not running() or _child[stream]!=pipe: return
			offset=i+1
		_buffers[stream]=buffer.slice(offset) if buffer.size()-offset<8192 else PackedByteArray()
	if phase=="starting" and Time.get_ticks_msec()>=_deadline:
		stop("未收到隧道启动确认，请检查节点或重试。")

func _event(line: String):
	if phase=="stopping" and line!="ERROR STOP": return
	var kind=line.get_slice(" ",0)
	var value=line.get_slice(" ",1)
	match kind:
		"ERROR":
			stop(ERRORS.get(value,ERRORS.SERVICE))
			if value=="MISSING" and configured():
				if validate(executable,profile,_port).error.is_empty(): start(_port)
				else: message="旧配置不可用，请安装并登录樱花启动器。"
		"OPEN": message="正在打开本机樱花启动器…"
		"LOCATE": message="正在按房主公网 IP 匹配最近的节点…"
		"CREATE": message="正在为本房间创建 UDP 隧道…"
		"WAIT":
			address=""; phase="starting"; message="正在等待樱花隧道上线…"
			_deadline=Time.get_ticks_msec()+WAIT_MS
		"ONLINE","SHARED":
			var parsed=Endpoint.parse(value,0)
			if not parsed.error.is_empty() or parsed.port==0 or parsed.display!=value or line!=kind+" "+value:
				stop(ERRORS.PROFILE); return
			address=parsed.display; phase="online"; shared=kind=="SHARED"
			message="沿用已开启的隧道，退房后仍在线" if shared else "樱花已连接，退房时停止映射"

func _line(line: String):
	var lower=line.to_lower()
	if "proxy conflict" in lower or "隧道已在线" in line:
		stop("隧道已在线，请勿在启动器和游戏中重复开启。")
	elif "login to server failed" in lower or "登录节点失败" in line or "start error" in lower or "隧道启动失败" in line:
		stop("连接失败，请在 SakuraFrp 检查节点和隧道配置。")
	elif "read from control connection eof" in lower or "控制连接读取失败" in line or "connection closed" in lower:
		address=""; phase="starting"; message="SakuraFrp 已断开，正在重连…"
		_deadline=Time.get_ticks_msec()+WAIT_MS
	elif "隧道启动成功" in line or "proxy is available now" in lower or "start proxy success" in lower:
		var resolved=_expected
		var first=line.find(">>")
		var last=line.find("<<",first+2)
		if first>=0 and last>first+2:
			var advertised=Endpoint.parse(line.substr(first+2,last-first-2),_expected.port)
			if advertised.error.is_empty() and advertised.port==_expected.port: resolved=advertised
		address=resolved.display; phase="online"; message="SakuraFrp 已连接"
