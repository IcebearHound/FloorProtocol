extends RefCounted
## A host may start one dedicated SakuraFrp UDP profile. Paths are local
## preferences; credentials, raw client output and commands never enter RPCs.
const Endpoint=preload("res://scripts/join_endpoint.gd")
const SETTINGS="user://sakura-frp.cfg"
const CLIENT_NAMES=["frpc.exe","frpc_windows_amd64.exe","frpc_windows_arm64.exe","frpc_windows_386.exe","frpc_windows_amd64_noupx.exe"]
const WAIT_MS=30000
var executable=""
var profile=""
var phase="idle"
var message=""
var address=""
var _child={}
var _expected={}
var _deadline=0
var _buffers={}

func load_settings():
	var config=ConfigFile.new()
	if config.load(SETTINGS)!=OK: return
	executable=str(config.get_value("local","client",""))
	profile=str(config.get_value("local","profile",""))

func configure(client: String,path: String,port: int) -> String:
	if running(): return "请先停止映射。"
	var parsed=validate(client,path,port)
	if not parsed.error.is_empty(): return parsed.error
	var config=ConfigFile.new()
	config.set_value("local","client",client)
	config.set_value("local","profile",path)
	if config.save(SETTINGS)!=OK: return "无法保存映射设置，请检查本机存储。"
	executable=client; profile=path
	return ""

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
	return [phase,message,address,configured()]

func button_text() -> String:
	if phase=="online": return "停止映射"
	if phase=="starting": return "取消映射"
	return "启动映射" if configured() else "设置映射"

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
	_buffers={"stdio":PackedByteArray(),"stderr":PackedByteArray()}
	_deadline=Time.get_ticks_msec()+WAIT_MS
	phase="starting"; message="正在连接 SakuraFrp…"

func stop(reason: String=""):
	# Never enumerate, restart or stop the player's launcher/other tunnels.
	var pid=int(_child.get("pid",-1))
	if pid>0 and OS.is_process_running(pid):
		var error=OS.kill(pid)
		if error!=OK and OS.is_process_running(pid):
			message="停止失败，请在本机关闭本房间的 frpc。"
			return
	_child={}; _buffers.clear(); _expected={}; _deadline=0
	address=""; message=reason; phase="idle" if reason.is_empty() else "error"

func poll():
	if not running(): return
	for stream in ["stdio","stderr"]:
		# On Windows a pipe whose child has exited cannot be peeked.
		if not OS.is_process_running(_child.pid):
			stop("frpc 已退出。请检查隧道配置和节点状态。"); return
		var pipe: FileAccess=_child[stream]
		# Bound the cost per frame. UTF-8 may split across reads.
		var count=mini(16384,pipe.get_length())
		if count<=0: continue
		var buffer: PackedByteArray=_buffers[stream]
		buffer.append_array(pipe.get_buffer(count))
		var offset=0
		for i in buffer.size():
			if buffer[i]!=10 and buffer[i]!=13: continue
			if i>offset: _line(buffer.slice(offset,i).get_string_from_utf8())
			if not running(): return
			offset=i+1
		_buffers[stream]=buffer.slice(offset) if buffer.size()-offset<8192 else PackedByteArray()
	if phase=="starting" and Time.get_ticks_msec()>=_deadline:
		stop("未收到隧道启动确认，请检查节点或重试。")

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
