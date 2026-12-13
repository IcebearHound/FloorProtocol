extends Node
## Scene devices use discrete keys; the phone only keeps their records.
var game
var power_display: Label3D
var switches={}
var seal
const Pair=preload("res://scripts/campaign/double_entry.gd")
var cartridges: Array[Node3D]=[]
var refills={}
const SIGNS={"身份复核 · 按住 E 解封":"身份复核","主大门  ·  按 E 抽拉开启":"07   /   夜班入口","电梯 · 长按 E 核验":"07   /   电梯","充电站 · 按住 E 充电":"充电站","冷却阀 · 按住 E 排障":"冷却阀","急救站 · 按住 E 稳定身份":"急救站","配电盘 · 校准回路":"备用配电   /   B"}

func _ready():
	if game.world.targets.has("power"): build()

func build():
	if is_instance_valid(power_display): return
	for signpost in game.world.find_children("*","Label3D",true,false):
		if SIGNS.has(signpost.text): signpost.text=SIGNS[signpost.text]
	for key in ["supply_6","supply_9"]:
		# Both the authored floor and its packed equivalent carry these anchors.
		var world=game.world; var dresser=world.dressing
		if not dresser.collected_nodes.has(key): continue
		dresser.supply_lights[key].hide()
		dresser.collected_nodes[key].hide()
		var stand=Node3D.new(); stand.name="FuseRack_"+key; world.add_child(stand)
		stand.position=world.targets[key].position-Vector3(0,.33,.05)
		world.box(Vector3(0,.048,0),Vector3(.44,.096,.33),world.mats.trim,false,stand)
		world.box(Vector3(0,.096,0),Vector3(.40,.024,.29),world.mats.black,false,stand)
		for side in [-1,1]:
			world.box(Vector3(side*.10,.16,0),Vector3(.028,.13,.095),world.mats.brass,false,stand)
			world.box(Vector3(side*.18,.06,0),Vector3(.018,.067,.335),world.mats.red,false,stand)
		var fuse=Node3D.new(); stand.add_child(fuse); refills[key]=fuse
		world.tube(Vector3(-.115,.225,0),Vector3(.115,.225,0),.043,world.mats.warm_emit,fuse)
		for side in [-1,1]:
			world.tube(Vector3(side*.10,.225,0),Vector3(side*.16,.225,0),.053,world.mats.brass,fuse)
	var at=game.world.targets.power.position
	power_display=game.world.text3("",at+Vector3(-.025,0,0),22,Color("cbd5be"),-PI/2,.0025)
	power_display.name="LivePowerReadout"
	power_display.position.y+=.14
	build_switches("power",power_display.position-Vector3.UP*.14,-PI/2)
	var panel=switches.power.root
	for side in [-1,1]:
		var x=side*.32
		game.world.box(Vector3(x,0,0),Vector3(.11,.37,.06),game.world.mats.trim,false,panel)
		game.world.box(Vector3(x,0,.035),Vector3(.08,.31,.016),game.world.mats.black,false,panel)
		var piece=Node3D.new(); panel.add_child(piece); cartridges.append(piece)
		game.world.tube(Vector3(x,-.11,.054),Vector3(x,.11,.054),.03,game.world.mats.warm_emit,piece)
		for end in [-1,1]:
			game.world.tube(Vector3(x,.09*end,.054),Vector3(x,.135*end,.054),.036,game.world.mats.brass,piece)
	for i in range(6):
		var key="order_console_"+str(i); var label=game.orders.labels[key]
		label.position.y+=.10
		build_switches(key,label.global_position-Vector3.UP*.10,label.rotation.y)

	seal=preload("res://scripts/campaign/archive_seal.gd").new()
	game.world.add_child(seal); seal.build(game)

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
	if not available(): return false
	var wheel=event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]
	if not wheel and (not event is InputEventKey or not event.pressed or event.echo): return false
	var key=game.local_player.aim_target()
	if wheel and not (Pair.active(game.state) and key==Pair.STATION): return false
	if not handles(key): return false
	if game.state.has("double_entry") and key!="power":
		if key!=Pair.STATION or not game.state.reception_done or not game.state.power_done or completed_console(key): return false
		if not game._near(game.local_player,key): return false
		var job=game.state.orders[Pair.LOCK]
		if wheel:
			var index=seal.strip(game.local_player)
			if index<0: return true # do not scroll inventory over the frame
			game.request_action("order_digit",str(Pair.LOCK)+":"+str(index)+(":-1" if event.button_index==MOUSE_BUTTON_WHEEL_UP else ""))
			return true
		if event.is_action_pressed("interact") and job.values!=job.code: return true
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_E:
		if completed_console(key): game.hud.notify(status(key),5)
		elif key.begins_with("order_note_"): game.request_action("read_order",key.get_slice("_",2))
		elif key.begins_with("order_console_") and int(key.get_slice("_",2))%2==1: game.request_action("order_submit",key.get_slice("_",2))
		elif key=="power" and not game.state.get("fuses_installed",false) and game.local_player.inventory.amount("fuse",game.local_player)>0:
			var inv=game.local_player.inventory
			if not inv.busy(game.local_player):
				if inv.equipped=="fuse": game.request_action("install_fuse")
				else: game.request_action("inventory_equip","fuse")
		else: game.hud.notify(status(key),5)
		return true
	if code>=KEY_1 and code<=KEY_3 and not key.begins_with("order_note_"):
		if completed_console(key): return false
		if key=="power" and (game.state.power_done or not game.state.fuses_installed): return false
		if key=="power": game.request_action("repair_digit",str(code-KEY_1+1))
		else: game.request_action("order_digit",key.get_slice("_",2)+":"+str(code-KEY_1))
		return true
	return false

func status(key: String) -> String:
	var s=game.state
	if key=="power":
		if s.get("power_done",false): return "备用配电已接通"
		var sequence=s.get("sequence",[1,2,3])
		return ("还缺 %d 枚保险丝 · "%(2-int(s.get("fuses_inserted",0))) if not s.get("fuses_installed",false) else "")+"回路顺序 %s → %s → %s · 已接通 %s / 3"%[sequence[0],sequence[1],sequence[2],s.get("repair_step",0)]
	var i=int(key.get_slice("_",2)); var job=s.orders[i]
	if not job.active: return "本班免检"
	if job.done: return "检修完成"
	if not job.seen: return "先到"+game.orders.NOTE_ROOMS[i]+"抄录同编号检修记录"
	if i%2==0: return "已接通 %s / 3 · 1 / 2 / 3 接通信号"%job.step
	return "A %s · B %s · C %s · E 提交配平"%job.values

func _process(delta):
	if not is_instance_valid(power_display): return
	power_display.visible=game.phase=="playing" and game.state.has("sequence") and not game.subway.active() and not (is_instance_valid(game.campaign) and game.campaign.active)
	for key in switches:
		switches[key].root.visible=power_display.visible and (key=="power" or not game.state.has("double_entry"))
	if not power_display.visible:
		seal.hide()
		# A direct platform restore has no floor frame before the phone
		# opens. Reconstruct the same local print from its saved cast.
		if game.phase=="playing" and game.subway.active() and Pair.active(game.state) and game.state.orders[Pair.LOCK].done:
			seal.projection.sync(game,game.state.orders[Pair.LOCK],delta)
		elif game.phase!="playing":
			seal.projection.clear()
		return
	seal.sync(game,delta)
	var s=game.state; var sequence=s.sequence
	for key in refills:
		var tube=refills[key]; tube.visible=s.get("containers",{}).get(key,{}).get("items",{}).get("fuse",0)>0
		var local=game.local_player
		var amount=clampf(local.hold_progress/2.,0.,1.) if is_instance_valid(local) and local.hold_key==key else 0.
		tube.position.y=amount*amount*.18
		tube.rotation.z=amount*.22
	for slot in cartridges.size():
		cartridges[slot].visible=s.fuses_installed or slot<int(s.get("fuses_inserted",0))
	power_display.text="B   /   0 7\n"+("回路接通" if s.power_done else "缺相" if not s.fuses_installed else "复位中" if s.elapsed<s.repair_next else "%s   %s   %s"%sequence)
	for key in switches:
		var job={} if key=="power" else s.orders[int(key.get_slice("_",2))]
		for i in range(3):
			var knob=switches[key].knobs[i]
			var engaged=sequence.slice(0,s.repair_step).has(i+1) if key=="power" else job.done or job.step>i
			knob.material_override.albedo_color=Color("89bc93") if engaged else Color("535e58")
			var value=1 if engaged else 0
			if key!="power" and int(key.get_slice("_",2))%2==1: value=job.values[i]
			knob.get_child(0).rotation.y=value*PI/2
