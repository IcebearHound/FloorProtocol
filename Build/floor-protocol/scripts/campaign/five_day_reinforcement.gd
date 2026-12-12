extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const REAR_FRAME="five_frame_back"
const REAR_PHOTO_HINT="[ Q ] 拍下后门玻璃边锁扣"
const BINDINGS={"front_frame":"five_frame_front","back_door":"five_frame_back","garage_shutter":"five_frame_shutter","garage_inner":"five_frame_inner","repair_crate":"five_repair_crate","garage_release":"five_garage_release"}
const DOORS={"front":"home_door","back":"garden_door_left","shutter":"garage_front","inner":"hall_door"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var bolts={}
var labels={}
var crate: Node3D
var hardware={}
var inner_keeper: Node3D
var stations={}
const WORK_SECONDS={"front":.85,"back":1.25,"shutter":.9,"inner":.85}
const WORK_COUNTS={"front":2,"back":1,"shutter":2,"inner":2}
const WORK_TITLES={"front":["前门 · 左框固定件","前门 · 右框固定件"],"back":["后门 · 内侧锁座护片"],"shutter":["卷帘 · 左轨夹具","卷帘 · 右轨夹具"],"inner":["车库内门 · 固定插销座","车库内门 · 推入插销" ]}

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="FourDoorReinforcement"; w.root.add_child(props)
	for row in [["front","前门框",Space.point(c,"A02",Vector3(-13.25,1.5,-19.23)),Space.point(c,"A02",Vector3(-12.9,.57,-20.15))],
		["back","后门框与玻璃边锁扣",Space.point(c,"A02",Vector3(-9.25,1.5,-30.9)),Space.point(c,"A02",Vector3(-9.2,.57,-29.9))],
		["shutter","车库卷帘轨道",Space.point(c,"A02",Vector3(-16.5,1.5,-19.35)),Space.point(c,"A02",Vector3(-16.5,.4,-20.5))],
		["inner","车库通往室内的小门",Space.point(c,"A02",Vector3(-12.86,1.5,-25.6)),Space.point(c,"A02",Vector3(-11.95,.57,-25.6))]]:
		w.anchor("five_frame_"+row[0],row[1],row[2],row[3]); c.targets["five_frame_"+row[0]].set_meta("door_proxy",DOORS[row[0]]); stations[row[0]]={"at":row[2],"approach":row[3],"title":row[1]}
		var label=Label3D.new(); label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.font_size=22; label.pixel_size=.0025; props.add_child(label); label.position=row[2]+Vector3(0,.45,0); label.rotation.y=PI if row[0] in ["front","shutter"] else PI/2 if row[0]=="inner" else 0; labels[row[0]]=label
	w.anchor("five_repair_crate","周师傅预留维修箱 · 四门材料",Space.point(c,"A02",Vector3(-17.2,1.1,-23)),Space.point(c,"A02",Vector3(-17.8,.35,-23)))
	w.anchor("five_garage_release","外部紧急释放机构 · 旧锁罩",Space.point(c,"A02",Vector3(-18.35,1.15,-18.93)),Space.point(c,"A02",Vector3(-18.2,.05,-17.9)),"garage_lock_cover")
	crate=w.visitors.asset("district/CopyPaperBox",.5); props.add_child(crate); crate.position=Space.point(c,"A02",Vector3(-17.2,.35,-23))
	for key in DOORS:
		bolts[key]=[]
		for i in 4:
			var at=Vector3.ZERO; var normal=Vector3.BACK
			match key:
				"front": at=Space.point(c,"A02",Vector3(-13.31 if i%2==0 else -12.41,.9 if i<2 else 2.5,-19.08)); normal=Vector3.FORWARD
				"back": at=Space.point(c,"A02",Vector3(-9.34 if i%2==0 else -8.16,.9 if i<2 else 2.75,-31.08))
				"shutter": at=Space.point(c,"A02",Vector3(-18.29 if i%2==0 else -14.73,.65 if i<2 else 2.6,-19.26)); normal=Vector3.FORWARD
				"inner": at=Space.point(c,"A02",Vector3(-12.95,.9 if i<2 else 2.6,-25.13 if i%2==0 else -26.1)); normal=Vector3.RIGHT
			var node=w.Assets.instantiate("frame_bolt"); props.add_child(node); node.position=at
			var basis=Basis(Vector3.UP,0 if normal==Vector3.BACK else PI) if key!="inner" else Basis(Vector3.UP,PI/2)
			bolts[key].append({"node":node,"at":at,"normal":normal,"basis":basis})

	for key in ["back","inner"]:
		var node=w.Assets.instantiate("inner_door_latch"); props.add_child(node); hardware[key]=[node]
		if key=="back":
			node.position=Space.point(c,"A02",Vector3(-8.12,1.15,-31.08)); node.scale=Vector3(1.25,1.4,1)
			for child in node.get_children():
				if not child.name.begins_with("LatchBase"): child.hide()
		else:
			node.position=Space.point(c,"A02",Vector3(-12.8,1.1,-25.32)); node.rotation.y=PI/2
			if builtin_inner_latch():
				fit_inner_latch(node)
				inner_keeper=build_inner_keeper(node.get_node("LatchBase").material_override)
	hardware["shutter"]=[]
	# Mount the clamps on the original rail's garage-facing surface. The old
	# far-side placement was hidden behind Door_frame_012's solid collider.
	for at in [Vector3(-18.22,.3,-19.25),Vector3(-14.79,.3,-19.25)]:
		var node=w.Assets.instantiate("garage_inner_stop"); props.add_child(node); node.position=Space.point(c,"A02",at); node.rotation.y=PI; hardware.shutter.append(node)

func builtin_inner_latch() -> bool:
	return c.map.get_meta("layout_revision","")=="huaiyin-v6"

func fit_inner_latch(node: Node3D):
	# Door_008's house-side face is 30 mm from the pivot plane. Put the
	# steel plate against that face, on the free edge away from the hinge.
	var pivot=c.door_pivot(DOORS.inner)
	var mount=pivot.global_transform*Transform3D(Basis(Vector3.UP,PI/2),Vector3(.033,.622,-.81))
	if node.global_transform!=mount: node.global_transform=mount

func build_inner_keeper(steel: Material) -> Node3D:
	var keeper=Node3D.new(); keeper.name="InnerDoorFrameKeeper"; props.add_child(keeper)
	keeper.position=Vector3(-12.938,1.125,-26.106)
	# The fixed frame carries a loop with a clearance through its middle.
	# Its back meets the original trim; the bolt retracts from it to swing.
	for part in [["Plate",Vector3(.065,.082,.009),Vector3(0,0,-.004)],
		["UpperJaw",Vector3(.038,.012,.038),Vector3(0,.020,.018)],
		["LowerJaw",Vector3(.038,.012,.038),Vector3(0,-.020,.018)],
		["OuterFace",Vector3(.009,.05,.038),Vector3(.022,0,.018)]]:
		var mesh=MeshInstance3D.new(); mesh.name=part[0]; keeper.add_child(mesh); mesh.position=part[2]
		var shape=BoxMesh.new(); shape.size=part[1]; mesh.mesh=shape; mesh.material_override=steel
	return keeper

func inner_work_site(step: int) -> Vector3:
	if builtin_inner_latch(): return Vector3(-12.93,1.13,-25.97 if step==0 else -26.015)
	return Space.point(c,"A02",Vector3(-12.76,1.13,-25.34 if step==0 else -25.19))

func restore(): props=null; bolts={}; labels={}; crate=null; hardware={}; inner_keeper=null; stations={}

func initialize(event: String):
	if event!="D3-05": return
	var states={}
	for key in DOORS: states[key]={"inspected":false,"fitted":false,"phase":"","tested":false,"locked":false}
	c.model.data.five_day.world["reinforcement"]={"doors":states,"materials":false,"glass_checked":false,"release_checked":false}
	w.set_door("garage_rear",false)
	c.model.record_activity("社区消息","明日可预约领取本地应急设备；社区现货当天到驿站自取，普通外地订单仍为次晨配送。",0)

func opening(key: String) -> float:
	var pivot=c.door_pivot(DOORS[key])
	if not is_instance_valid(pivot): return -1.0
	if pivot.get_meta("door_motion","") in ["sliding","shutter"]: return float(pivot.get_meta("opening",0))
	# Normal closure records a zero target angle. Measure the physical leaf
	# against its full swing, rather than magnifying animation residue 100x.
	var angle=absf(float(c.model.data.flags.get(DOORS[key]+"_angle",0)))
	if angle<.1: angle=absf(float(pivot.get_meta("open_angle",PI/2)))
	return clampf(absf(pivot.rotation.y)/maxf(.01,angle),0,1)

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-05": return ""
	var s=c.model.data.five_day.world.reinforcement
	var key=task.get_slice("_",0)
	if task.ends_with("_fit") and not fit_complete(key):
		var why=fit_access(key)
		return why if not why.is_empty() else "继续安装当前固定件，再到下一处实体安装位。"
	if task.ends_with("_test") and not s.doors[key].tested: return "用门把手完整开门，再关好。"
	if task in DOORS and (not s.doors[task].tested or opening(task)>.025): return "先完成这扇门的实际开合测试，并等门扇合实。"
	if task=="rest":
		for door in DOORS:
			if not s.doors[door].locked or opening(door)>.025: return "四处门都必须合实落锁。"
		if not w.preparation.sleep.ready(): return "请让全队回到各自分配的楼上卧室床边。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D3-05": return
	var s=c.model.data.five_day.world.reinforcement; var key=task.get_slice("_",0)
	if task=="materials": s.materials=true
	elif task.ends_with("_check"): s.doors[key].inspected=true
	elif task.ends_with("_fit"):
		s.doors[key].fitted=true
		s.doors[key].phase="reset_closed" if opening(key)>.025 else ""
	elif task in DOORS: s.doors[task].locked=true
	elif task=="weakness":
		s.glass_checked=true; s.erase("rear_photo_pending")
	elif task=="release": s.release_checked=true

func rear_photo_offered(view: Dictionary,key: String) -> bool:
	if key!=REAR_FRAME or not w.Rules.active(view): return false
	var f=view.five_day
	if f.event!="D3-05" or f.failed or not f.done.has("back") or f.done.has("weakness"): return false
	var state=f.world.get("reinforcement",{})
	if state.get("rear_photo_pending",false) or state.get("glass_checked",false): return false
	if not state.get("doors",{}).get("back",{}).get("locked",false) or view.get("flags",{}).get("garden_door_left_open",false): return false
	# Once all four are done, the same site offers the original E interaction.
	return not w.Rules.available(view,w.Rules.find_task(view,"weakness"))

func take_rear_photo(id: int,station: String) -> bool:
	if station!="back_door" or c.paused or c.failure or not c.game.authority or not rear_photo_offered(c.model.data,REAR_FRAME): return false
	if not is_instance_valid(c.door_pivot(DOORS.back)) or opening("back")>=.025: return false
	var p=c.game.players.get(id)
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if not physical.live(p) or p.focus_blocked or (p.local and c.game.ui_block) or not physical.aimed(p,c.targets.get(REAR_FRAME),4.6): return false
	c.model.data.five_day.world.reinforcement["rear_photo_pending"]=true
	return true

func test_complete(key: String) -> bool:
	return c.model.data.five_day.world.get("reinforcement",{}).get("doors",{}).get(key,{}).get("tested",false)

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	var s=f.world.get("reinforcement",{})
	if s.is_empty(): return
	# Finished reinforcement is permanent; the resident's latch is reversible.
	# A normal opening releases it, and a fully closed leaf re-engages it.
	# The outside release inspection must remain reachable after four-door work.
	for key in DOORS:
		if f.get("doors",{}).get(key,{}).get("reinforced",false):
			s.doors[key].locked=not c.model.flag(DOORS[key]+"_open") and opening(key)<.025
	if f.event!="D3-05": return
	for id in held.keys():
		var task=str(held[id].task)
		if not task.ends_with("_fit"): continue
		var key=task.get_slice("_",0)
		if key not in DOORS or not fit_access(key).is_empty(): held.erase(id); continue
		var p=c.game.players.get(id); var target=c.targets["five_frame_"+key]
		if not is_instance_valid(p) or not w.interaction.looking(p,target): held.erase(id); continue
		var work=work_state(key); work.actor=int(id)
		if int(work.stage)<int(WORK_COUNTS[key]):
			work.elapsed=minf(float(WORK_SECONDS[key]),float(work.elapsed)+minf(delta,.25))
			if float(work.elapsed)>=float(WORK_SECONDS[key]):
				work.stage=int(work.stage)+1; work.elapsed=0.0
				c.game.sound.spatial("door",target.global_position,-27)
				place_work_target(key,c.model.data.five_day)
		var hold=f.holds.get(task,{})
		if not hold.is_empty(): hold.progress=3.0 if fit_complete(key) else minf(2.7,3.0*(float(work.stage)+float(work.elapsed)/float(WORK_SECONDS[key]))/float(WORK_COUNTS[key]))
	for key in DOORS:
		var door=s.doors[key]
		if not door.fitted or door.tested: continue
		if door.phase=="reset_closed":
			if c.model.flag(DOORS[key]+"_open") or opening(key)>.025: continue
			door.phase=""
		if door.phase=="opening": door.phase=""
		elif door.phase=="closing": door.phase="opened"
		if door.phase=="" and opening(key)>.98: door.phase="opened"
		elif door.phase=="opened" and not c.model.flag(DOORS[key]+"_open") and opening(key)<.025:
			door.tested=true; door.phase="tested"

func door_intercept(id: int,key: String) -> bool:
	if not w.enabled() or c.model.data.five_day.event!="D3-05": return false
	var s=c.model.data.five_day.world.get("reinforcement",{})
	if s.is_empty(): return false
	if key=="garage_rear": c.send_message(id,"车库后侧辅助卷帘已收好；本次加固车库主门和通往室内的小门。"); return true
	return false

func visuals():
	if not is_instance_valid(props): return
	# Day-four replacement hardware has its own work surfaces at these frames.
	# Retire the previous day's overlapping work areas while preserving every
	# bolt and moving door, then restore them for the later physical repair tasks.
	for target in BINDINGS.values(): c.targets[target].collision_layer=0 if c.public.five_day.event=="D4-02" else 4
	var s=c.public.five_day.get("world",{}).get("reinforcement",{}); props.visible=not s.is_empty()
	if s.is_empty(): return
	crate.visible=not s.materials
	for key in DOORS:
		var door=s.doors[key]; var work=door.get("work",{}); var progress=1.0 if door.fitted else 0.0
		if not work.is_empty(): progress=1.0 if door.fitted else clampf((float(work.stage)+float(work.elapsed)/float(WORK_SECONDS[key]))/float(WORK_COUNTS[key]),0,1)
		place_work_target(key,c.public.five_day)
		for index in bolts[key].size():
			var bolt=bolts[key][index]
			var amount=clampf(progress*2-float(index%2),0,1) if key in ["front","shutter"] else progress
			bolt.node.visible=amount>0
			var bolt_position=bolt.at+bolt.normal*.07*(1-amount)
			var bolt_basis=bolt.basis*Basis(Vector3.BACK,amount*TAU*2)
			if bolt.node.position!=bolt_position: bolt.node.position=bolt_position
			if bolt.node.basis!=bolt_basis: bolt.node.basis=bolt_basis
		if hardware.has(key):
			for index in hardware[key].size():
				var node=hardware[key][index]; var amount=clampf(progress*2-index,0,1) if key=="shutter" else progress
				node.visible=amount>0
				if key=="shutter":
					for part in [node.get_node("StopArm"),node.get_node("RubberShoe")]:
						var part_rotation=part.rotation; part_rotation.x=-.7*(1-amount)
						if part.rotation!=part_rotation: part.rotation=part_rotation
				elif key=="inner":
					if is_instance_valid(inner_keeper):
						fit_inner_latch(node)
						inner_keeper.visible=node.visible
					var pin=node.get_node("SlidingPin"); var handle=node.get_node("ReleaseHandle")
					var slid=.12*(1-clampf(progress*2-1,0,1))+.12*opening(key)
					if is_instance_valid(inner_keeper): slid=.025-slid
					var pin_position=pin.position; pin_position.x=slid
					var handle_position=handle.position; handle_position.x=.028+slid
					if pin.position!=pin_position: pin.position=pin_position
					if handle.position!=handle_position: handle.position=handle_position
					var intact=c.public.five_day.get("doors",{}).get("inner",{}).get("damage","")!="bolt"
					pin.visible=intact; handle.visible=intact
				elif key=="back":
					var plate_rotation=node.rotation; plate_rotation.y=-.45*(1-amount)
					if node.rotation!=plate_rotation: node.rotation=plate_rotation
		labels[key].visible=false

func dialogue(task: String) -> String:
	if task=="materials": return "周师傅留下四组固定螺栓和配件，足够四处门，不需要再外出采购。先检查门框，再安装并试开合。"
	if task=="front_check": return "前门两侧框可装固定件。分别拧紧左、右框，再用原门把手试开合。"
	if task=="back_check": return "先用原把手打开后门，露出内侧锁座，再装锁座护片。玻璃仍是可伸手触及的弱点。"
	if task=="shutter_check": return "先升起原卷帘门，露出两侧轨道下端，再逐侧扣紧夹具。"
	if task=="inner_check": return "先合上内门，固定插销座，再把插销推入。原把手开门时会释放插销。"
	if task=="front_fit": return "前门左右固定件已拧紧。用原门把手实际开合，再落锁。"
	if task=="back_fit": return "后门内侧锁座护片已贴合。实际开合检查，玻璃弱点仍需补板。"
	if task=="shutter_fit": return "左右轨道夹具已扣紧。试着放下、升起再收好卷帘，确认不刮轨。"
	if task=="inner_fit": return "车库内门插销座已固定，插销已推入。用原把手释放它，实际开合后落锁。"
	if task.ends_with("_test"): return "门已完整打开并合实，可以落锁。"
	if task in DOORS: return "固定件咬住了门框，锁扣已扣紧。"
	if task=="weakness": return "玻璃边上的锁扣能从近处够到。周师傅看过照片：玻璃旁边也得挡一下，从这儿能伸手进去。今天先记下来，明日补板。"
	if task=="release": return "车库外部紧急释放机构的旧锁罩失去保护。周师傅：外头那锁，罩子都烂了，得换。明日采购清单已记录。"
	return ""

func work_state(key: String) -> Dictionary:
	var door=c.model.data.five_day.world.reinforcement.doors[key]
	if not door.has("work"): door["work"]={"stage":int(WORK_COUNTS[key]) if door.fitted else 0,"elapsed":0.0,"actor":0}
	return door.work

func fit_complete(key: String) -> bool:
	var door=c.model.data.five_day.world.reinforcement.doors[key]
	return door.fitted or int(work_state(key).stage)>=int(WORK_COUNTS[key])

func fit_access(key: String) -> String:
	if fit_complete(key): return ""
	if key=="back" and opening(key)<.85: return "先用原后门把手开门，露出内侧锁座。"
	if key=="shutter" and opening(key)<.98: return "先用原卷帘门操作位升起门扇，露出两侧轨道下端。"
	if key in ["front","inner"] and opening(key)>.025: return "先用原门把手合实门扇，让固定件与门框对齐。"
	return ""

func place_work_target(key: String,f: Dictionary):
	var target=c.targets.get("five_frame_"+key)
	if not is_instance_valid(target) or not stations.has(key): return
	var door=f.world.get("reinforcement",{}).get("doors",{}).get(key,{})
	var working=f.event=="D3-05" and door.get("inspected",false) and not door.get("fitted",false)
	if not working:
		if target.position!=stations[key].at: target.position=stations[key].at
		target.set_meta("approach",stations[key].approach); target.set_meta("title",stations[key].title); return
	var stage=mini(int(door.get("work",{}).get("stage",0)),int(WORK_COUNTS[key])-1)
	var at=Vector3.ZERO; var approach=Vector3.ZERO
	match key:
		"front": at=Vector3(-13.25 if stage==0 else -12.41,1.5,-19.03); approach=Vector3(at.x,.57,-20.1)
		"back": at=Vector3(-8.12,1.25,-31.04); approach=Vector3(-8.4,.57,-29.9)
		"shutter": at=Vector3(-18.22 if stage==0 else -14.79,.47,-19.42); approach=Vector3(at.x-(.4 if stage==1 else 0.0),.4,-20.25)
		"inner": at=Vector3(-12.76,1.13,-25.32 if stage==0 else -25.19); approach=Vector3(-11.95,.57,-25.32)
	var target_position=inner_work_site(stage) if key=="inner" and is_instance_valid(inner_keeper) else Space.point(c,"A02",at)
	if target.position!=target_position: target.position=target_position
	target.set_meta("approach",Space.point(c,"A02",approach)); target.set_meta("title",WORK_TITLES[key][stage])

func claim_work(event: String,task: String,who: Dictionary):
	# The final resident latch is also a held work slot. Preserve its
	# progress when a still-online operator releases E or leaves the frame.
	if event!="D3-05" or (not task.ends_with("_fit") and task not in DOORS): return
	var hold=c.model.data.five_day.holds.get(task,{}); var id=int(who.get("id",0)); var primary=int(hold.get("actor",0))
	if hold.is_empty() or id<=0 or primary==id or w.request_context(id,str(who.station)).is_empty(): return
	var previous=w.inputs.get(primary,{})
	var live=c.game.players.has(primary) and previous.get("held",false) and previous.get("task","")==task and float(c.model.data.total_time)-float(previous.get("at",-1))<=.3
	if live and not w.request_context(primary,str(who.station)).is_empty(): return
	hold.actor=id; w.inputs.erase(primary)
