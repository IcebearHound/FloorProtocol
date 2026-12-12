extends Node
var game: Node
var elapsed=0.0
var samples: Array=[]
var active=false
var section=0

func _ready():
	game.start_solo()
	game.hud.rules_visible=false
	game.state.rules=[]
	game.state.phase_until=6.0
	game.local_player.position=Vector3(0,0,-27)
	active=true
	print("PERFORMANCE_START renderer=",RenderingServer.get_current_rendering_method())

func _process(delta):
	if not active: return
	elapsed+=delta
	var p=game.local_player
	if elapsed>8 and section==0:
		p.position=Vector3(-14.5,0,-31)
		section=1
	if elapsed>14 and section==1:
		p.position=Vector3(7.2,0,-46)
		section=2
	if elapsed>3: samples.append(delta*1000)
	if elapsed<6 or elapsed>12 and elapsed<17:
		Input.action_press("forward")
		Input.action_release("back")
	else:
		Input.action_release("forward")
		Input.action_press("back")
	p.monitor=elapsed>6 and elapsed<11 or elapsed>16
	p.channel=int(elapsed)%4
	p.yaw=sin(elapsed*.6)*.14
	if elapsed>20:
		active=false
		Input.action_release("forward")
		Input.action_release("back")
		samples.sort()
		var total=0.0
		for n in samples: total+=n
		var data={"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"resolution":str(get_viewport().size),"warmup_seconds":3,"measured_seconds":17,"frames":samples.size(),"average_fps":snappedf(1000.0/(total/samples.size()),.1),"median_frame_ms":snappedf(samples[samples.size()/2],.01),"p95_frame_ms":snappedf(samples[int(samples.size()*.95)],.01),"p99_frame_ms":snappedf(samples[int(samples.size()*.99)],.01),"max_frame_ms":snappedf(samples[-1],.01),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
		data["includes_director_and_mimic"]=game.state.encounters>0
		data["areas"]=["sealed vestibule","west loop","pump room"]
		data["active_monsters"]=game.state.get("monsters",[]).size()
		var output="res://qa/performance.json"
		if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"):
			output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("performance.json")
		var f=FileAccess.open(output,FileAccess.WRITE)
		f.store_string(JSON.stringify(data,"  "))
		print("PERFORMANCE_COMPLETE ",JSON.stringify(data))
		get_tree().quit()
