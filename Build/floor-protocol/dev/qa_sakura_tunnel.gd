extends SceneTree
## Run only in Test-Game's disposable profile with its compiled offline stub.
const Tunnel=preload("res://scripts/sakura_tunnel.gd")
const PORT=24572
const PROFILE="""[common]
server_addr = relay.example
server_port = 7000
user = private-fixture
[room]
type = udp
local_ip = 127.0.0.1
local_port = 24572
remote_port = 33301
"""
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var client=""
var checks=0
var failures=0
var tunnel=Tunnel.new()

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func write_ini(name: String,content: String=PROFILE) -> String:
	var path=folder.path_join(name+".ini")
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(content)
	return path

func until(phase: String,endpoint: String="") -> bool:
	var until_ms=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<until_ms:
		tunnel.poll()
		if tunnel.phase==phase and tunnel.address==endpoint: return true
		await process_frame
	print("TIMEOUT waiting for ",phase,", got ",tunnel.phase," / ",tunnel.message)
	return false

func run():
	folder=folder.replace("\\","/")
	client=folder.path_join("frpc.exe")
	if OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")!="1" or not FileAccess.file_exists(client) or FileAccess.file_exists(Tunnel.SETTINGS):
		quit(2); return
	for example in [
		PROFILE.replace("udp","tcp"),PROFILE.replace("24572","29572"),
		PROFILE.replace("33301","0"),PROFILE.replace("33301","66001"),
		PROFILE.replace("127.0.0.1","10.0.0.5"),PROFILE.replace("relay.example","http://wrong/"),
		PROFILE+"[extra]\ntype = tcp\n",PROFILE+"local_port = 24572\n",
		PROFILE+"plugin = http_proxy\n",PROFILE.replace("7000","7000\nincludes = more.ini"),
		PROFILE.replace("24572","{{ .Envs.PORT }}"),PROFILE.replace("7000","7000\nlog_file = out.txt")
	]:
		var rejected=Tunnel.validate(client,write_ini("invalid",example),PORT)
		check(not rejected.error.is_empty() and not str(rejected).contains("private-fixture"),"reject unsafe or incompatible profile")
	check(not tunnel.running() and not tunnel.configured(),"no implicit start")
	tunnel._event("LOCATE")
	check("公网 IP" in tunnel.message and tunnel.address.is_empty(),"show nearest-node progress without an address")
	tunnel._event("ERROR LOCATION")
	check(tunnel.phase=="error" and "定位" in tunnel.message and tunnel.address.is_empty(),"location failure offers retry")
	tunnel.bridge_path=client
	OS.set_environment("FLOOR_FIXTURE_MODE","login")
	tunnel.one_click(PORT)
	check(await until("error") and "登录" in tunnel.message and not tunnel.running(),"login stays in the launcher")
	OS.set_environment("FLOOR_FIXTURE_MODE","shared")
	tunnel.one_click(PORT)
	check(await until("online","edge.example:33301") and tunnel.shared,"recognize already running tunnel")
	tunnel._event("WAIT")
	check(tunnel.address.is_empty(),"reconnection withdraws the previous endpoint")
	tunnel._event("ONLINE [2001:db8::1]:45555")
	check(tunnel.address=="[2001:db8::1]:45555","IPv6 with external port")
	tunnel._event("ONLINE edge.example")
	check(tunnel.address.is_empty() and tunnel.phase=="error","no guessed port")
	check(not FileAccess.file_exists(Tunnel.SETTINGS),"no preferences or keys written")
	var ini=write_ini("同伴 test")
	var legacy=ConfigFile.new()
	legacy.set_value("local","client",client); legacy.set_value("local","profile",ini)
	legacy.save(Tunnel.SETTINGS)
	tunnel=Tunnel.new(); tunnel.load_settings()
	check(tunnel.profile==ini and not tunnel.running(),"restart restores preferences only")
	tunnel.start(PORT+1)
	check(not tunnel.running() and tunnel.phase=="error","recheck port on every start")
	tunnel.bridge_path=client
	OS.set_environment("FLOOR_FIXTURE_MODE","missing")
	tunnel.one_click(PORT)
	check(await until("online","edge.example:33301") and not tunnel._bridge,"old saved profile still works without launcher")
	tunnel.stop()
	tunnel.start(PORT)
	check(tunnel.phase=="starting" and tunnel.address=="","do not advertise just because a process exists")
	var pid=int(tunnel._child.get("pid",-1))
	tunnel.start(PORT)
	check(pid>0 and int(tunnel._child.get("pid",-2))==pid,"do not double start")
	check(await until("online","edge.example:33301"),"UTF-8 split output and node's official advertised endpoint")
	tunnel.stop()
	check(tunnel.phase=="idle" and tunnel.address.is_empty() and not OS.is_process_running(pid),"stop only the owned client")
	for case_name in ["busy","offline","closed","timeout"]:
		tunnel.profile=write_ini(case_name); tunnel.start(PORT)
		if case_name=="timeout": tunnel._deadline=Time.get_ticks_msec()-1
		check(await until("error") and not tunnel.running() and not tunnel.message.contains("private"),"sanitized failure: "+case_name)
	tunnel.profile=write_ini("reconnect"); tunnel.start(PORT)
	check(await until("online","edge.example:33301"),"first connection")
	check(await until("starting"),"no stale address during reconnect")
	check(await until("online","second.example:33301"),"reconnection picks new endpoint")
	tunnel.stop()
	print("SAKURA_FRP ",checks," checks; failures=",failures)
	quit(1 if failures>0 else 0)
