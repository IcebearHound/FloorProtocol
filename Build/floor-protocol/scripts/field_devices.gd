extends Node
## Scene devices use discrete keys; the phone only keeps their records.
var game
var power_display: Label3D
var switches={}

func _ready():
	if game.world.targets.has("power"): build()

func build():
	if is_instance_valid(power_display): return
	var at=game.world.targets.power.position
	power_display=game.world.text3("",at+Vector3(-.025,0,0),22,Color("cbd5be"),-PI/2,.0025)
	power_display.name="LivePowerReadout"
	power_display.position.y+=.14
	build_switches("power",power_display.position-Vector3.UP*.14,-PI/2)
	for i in range(6):
		var key="order_console_"+str(i); var label=game.orders.labels[key]
		label.position.y+=.10
		build_switches(key,label.global_position-Vector3.UP*.10,label.rotation.y)

func build_switches(key: String,at: Vector3,angle: float):
	var housing=Node3D.new(); housing.name="Switches_"+key; game.world.add_child(housing); housing.position=at; housing.rotation.y=angle
	var parts=[]
	for i in range(3):
		var knob=MeshInstance3D.new(); knob.mesh=CylinderMesh.new(); knob.mesh.top_radius=.037; knob.mesh.bottom_radius=.043; knob.mesh.height=.028; knob.rotation.x=PI/2; knob.position=Vector3((i-1)*.15,-.15,0); housing.add_child(knob)
		var material=StandardMaterial3D.new(); material.albedo_color=Color("535e58"); material.metallic=.6; material.roughness=.45; knob.material_override=material
		var needle=MeshInstance3D.new(); needle.mesh=BoxMesh.new(); needle.mesh.size=Vector3(.008,.008,.052); knob.add_child(needle); needle.position.y=.016
		var ink=StandardMaterial3D.new(); ink.albedo_color=Color("dcd7ad"); needle.material_override=ink
		parts.append(knob)
	switches[key]={"root":housing,"knobs":parts}

func available() -> bool:
	var p=game.local_player
	return game.phase=="playing" and is_instance_valid(p) and not game.ui_block and game.pointer.gameplay() and not game.hud.rules_visible and not p.hidden and not p.captured and not p.monitor and p.death_until<=game.state.get("elapsed",0) and not (is_instance_valid(game.campaign) and game.campaign.active)

func handles(key: String) -> bool:
	return key=="power" or key.begins_with("order_note_") or key.begins_with("order_console_")

func completed_console(key: String) -> bool:
	if not key.begins_with("order_console_"): return false
	var index=int(key.get_slice("_",2))
	var jobs: Array=game.state.get("orders",[])
	return index>=0 and index<jobs.size() and jobs[index].active and jobs[index].done

func input(event: InputEvent) -> bool:
	if not available() or not event is InputEventKey or not event.pressed or event.echo: return false
	var key=game.local_player.aim_target()
	if not handles(key): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_E:
		if completed_console(key): game.hud.notify(status(key),5)
		elif key.begins_with("order_note_"): game.request_action("read_order",key.get_slice("_",2))
		elif key.begins_with("order_console_") and int(key.get_slice("_",2))%2==1: game.request_action("order_submit",key.get_slice("_",2))
		elif key=="power" and not game.state.get("fuses_installed",false) and game.local_player.inventory.equipped=="fuse": return false
		else: game.hud.notify(status(key),5)
		return true
	if code>=KEY_1 and code<=KEY_3 and not key.begins_with("order_note_"):
		if completed_console(key): return false
		if key=="power": game.request_action("repair_digit",str(code-KEY_1+1))
		else: game.request_action("order_digit",key.get_slice("_",2)+":"+str(code-KEY_1))
		return true
	return false

func hint(key: String) -> String:
	if key=="power": return "1 / 2 / 3 接通回路 · E 查看设备状态"
	if key.begins_with("order_note_"): return "E 抄录检修记录"
	if key.begins_with("order_console_"):
		if completed_console(key): return "E 查看检修结果"
		return "1 / 2 / 3 接通信号" if int(key.get_slice("_",2))%2==0 else "1 调 A · 2 调 B · 3 调 C · E 提交配平"
	return ""

func status(key: String) -> String:
	var s=game.state
	if key=="power":
		if s.get("power_done",false): return "备用配电已接通"
		var sequence=s.get("sequence",[1,2,3])
		return ("待安装 2 枚保险丝 · " if not s.get("fuses_installed",false) else "")+"回路顺序 %s → %s → %s · 已接通 %s / 3"%[sequence[0],sequence[1],sequence[2],s.get("repair_step",0)]
	var i=int(key.get_slice("_",2)); var job=s.orders[i]
	if not job.active: return "本班免检"
	if job.done: return "检修完成"
	if not job.seen: return "先到"+game.orders.NOTE_ROOMS[i]+"抄录同编号检修记录"
	if i%2==0: return "已接通 %s / 3 · 1 / 2 / 3 接通信号"%job.step
	return "A %s · B %s · C %s · E 提交配平"%job.values

func _process(_delta):
	if not is_instance_valid(power_display): return
	power_display.visible=game.phase=="playing" and game.state.has("sequence") and not game.subway.active() and not (is_instance_valid(game.campaign) and game.campaign.active)
	for controls in switches.values(): controls.root.visible=power_display.visible
	if not power_display.visible: return
	var s=game.state; var sequence=s.sequence
	power_display.text="备用回路 B\n%s → %s → %s\n%s\n1 / 2 / 3"%[sequence[0],sequence[1],sequence[2],"已接通" if s.power_done else "复位中" if s.elapsed<s.repair_next else "%s / 3"%s.repair_step]
	for key in switches:
		var job={} if key=="power" else s.orders[int(key.get_slice("_",2))]
		for i in range(3):
			var knob=switches[key].knobs[i]
			var engaged=sequence.slice(0,s.repair_step).has(i+1) if key=="power" else job.done or job.step>i
			knob.material_override.albedo_color=Color("89bc93") if engaged else Color("535e58")
			var value=1 if engaged else 0
			if key!="power" and int(key.get_slice("_",2))%2==1: value=job.values[i]
			knob.get_child(0).rotation.y=value*PI/2
