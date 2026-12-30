extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const REAR_FRAME="five_frame_back"
const REAR_PHOTO_HINT="[ Q ] 拍下锁扣"
const BINDINGS={"front_frame":"five_frame_front","back_door":"five_frame_back","garage_shutter":"five_frame_shutter","garage_inner":"five_frame_inner","repair_crate":"five_repair_crate","garage_release":"five_garage_release"}
const Workflow=preload("res://scripts/campaign/five_day_workflow.gd")
const DOORS=Workflow.DOORS
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var bolts={}
var marks={}
var previous_latches={}
var clip_light: SpotLight3D
const Items=preload("res://scripts/campaign/physical_items.gd")
const SEAT_TIME=.42
const Chest=preload("res://scripts/campaign/fitting_chest.gd")
var crate: Node3D
var hardware={}
const Receivers=preload("res://scripts/campaign/frame_receivers.gd")
const Driver=preload("res://scripts/campaign/frame_driver.gd")
var drivers={}
var inserts=preload("res://scripts/campaign/repair_fittings.gd").new()
var inner_keeper: Node3D
var stations={}
var work_event=""
const WORK_SECONDS={"front":.85,"back":1.25,"shutter":.9,"inner":.85}
const WORK_COUNTS={"front":2,"back":1,"shutter":2,"inner":2}
const WORK_TITLES={"front":["前门 · 右框固定件","前门 · 左框固定件"],"back":["后门 · 内侧锁座护片"],"shutter":["卷帘 · 右轨夹具","卷帘 · 左轨夹具"],"inner":["车库内门 · 固定插销座","车库内门 · 推入插销" ]}

func setup(world):
	w=world; c=w.c; work_event=""; props=Node3D.new(); props.name="FourDoorReinforcement"; w.root.add_child(props)
	for row in [["front","前门框",Space.point(c,"A02",Vector3(-13.25,1.5,-19.23)),Space.point(c,"A02",Vector3(-12.9,.57,-20.15))],
		["back","后门框与玻璃边锁扣",Space.point(c,"A02",Vector3(-9.25,1.5,-30.9)),Space.point(c,"A02",Vector3(-9.2,.57,-29.9))],
		["shutter","车库卷帘轨道",Space.point(c,"A02",Vector3(-16.5,1.5,-19.35)),Space.point(c,"A02",Vector3(-16.5,.4,-20.5))],
		["inner","车库通往室内的小门",Space.point(c,"A02",Vector3(-12.86,1.5,-25.6)),Space.point(c,"A02",Vector3(-11.95,.57,-25.6))]]:
		w.anchor("five_frame_"+row[0],row[1],row[2],row[3]); c.targets["five_frame_"+row[0]].set_meta("door_proxy",DOORS[row[0]]); stations[row[0]]={"at":row[2],"approach":row[3],"title":row[1]}
		marks[row[0]]=make_marker(row[0])
	clip_light=SpotLight3D.new(); clip_light.name="WorkClip"; props.add_child(clip_light)
	clip_light.light_color=Color("ffd9ab"); clip_light.light_energy=1.65
	clip_light.spot_range=2.4; clip_light.spot_angle=27; clip_light.spot_angle_attenuation=1.25
	clip_light.light_cull_mask=1|c.home_lighting.LAYER; clip_light.hide()
	w.anchor("five_repair_crate","周师傅预留维修箱 · 四门材料",Space.point(c,"A02",Chest.DECK+Vector3.UP*.095),Space.point(c,"A02",Vector3(-17.14,.35,-23.04)))
	c.targets.five_repair_crate.get_child(0).shape.size=Vector3(.385,.36,.49)
	w.anchor("five_garage_release","外部紧急释放机构 · 旧锁罩",Space.point(c,"A02",Vector3(-18.43,1.15,-18.87)),Space.point(c,"A02",Vector3(-18.2,.05,-17.9)))
	inserts.install(w)
	var tool=Driver.driver_mesh()
	for key in DOORS:
		var driver=Driver.new()
		driver.install(props,tool,key)
		drivers[key]=driver
		bolts[key]=[]

	for key in ["back","inner"]:
		var node=w.Assets.instantiate("inner_door_latch"); props.add_child(node); hardware[key]=[node]
		if key=="back":
			for child in node.get_children():
				if not child.name.begins_with("LatchBase"): child.hide()
		else:
			node.position=Space.point(c,"A02",Vector3(-12.8,1.1,-25.32)); node.rotation.y=PI/2
			if builtin_inner_latch():
				fit_inner_latch(node)
				inner_keeper=build_inner_keeper(node.get_node("LatchBase").material_override)
	hardware["shutter"]=[]
	for i in 2:
		var node=w.Assets.instantiate("garage_inner_stop")
		props.add_child(node); node.rotation.y=PI; hardware.shutter.append(node)
	Receivers.attach_all(self)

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

func restore():
	inserts.clear()
	props=null; bolts={}; drivers={}; marks={}; previous_latches={}; crate=null; hardware={}; inner_keeper=null; stations={}

func initialize(event: String):
	# A direct night checkpoint may not include the earlier workbench
	# session. Display the same four already-fitted assemblies in that case.
	var night=event=="D3-06"
	if night and c.model.data.five_day.world.has("reinforcement"): return
	if not night and event!="D3-05": return
	var states={}
	for key in DOORS: states[key]={"inspected":night,"fitted":night,"phase":"seated" if night else "","tested":night,"locked":night}
	c.model.data.five_day.world["reinforcement"]={"doors":states,"materials":night,"glass_checked":night,"release_checked":night}
	if night: return
	w.set_door("garage_rear",false)
	c.model.record_activity("社区消息","明日可预约领取本地应急设备；社区现货当天到驿站自取，普通外地订单仍为次晨配送。",0)

func opening(key: String) -> float:
	var pivot=c.door_pivot(DOORS[key])
	if not is_instance_valid(pivot): return -1.0
	if pivot.get_meta("door_motion","") in ["sliding","shutter"]: return float(pivot.get_meta("opening",0))
	# Normal closure records a zero target angle. Measure the physical leaf
	# against its full swing, rather than magnifying animation residue 100x.
	var flags=c.model.data.flags if c.game.authority else c.public.flags
	var angle=absf(float(flags.get(DOORS[key]+"_angle",0)))
	if angle<.1: angle=absf(float(pivot.get_meta("open_angle",PI/2)))
	return clampf(absf(pivot.rotation.y)/maxf(.01,angle),0,1)

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D3-05": return ""
	var s=c.model.data.five_day.world.reinforcement
	var key=task.get_slice("_",0)
	if task=="weakness" and (c.model.flag("garden_door_left_open") or opening("back")>=.025): return "等后门合实再拍。"
	if task.ends_with("_fit") and not fit_complete(key):
		var why=fit_access(key)
		return why if not why.is_empty() else "继续安装当前固定件，再到下一处实体安装位。"
	if task.ends_with("_test") and not s.doors[key].tested: return "门还没合实。"
	if task in DOORS and (not s.doors[task].tested or opening(task)>.025): return "等锁扣弹回原位。"
	if task=="rest":
		for door in DOORS:
			if not s.doors[door].locked or opening(door)>.025: return "先"+Workflow.CLOSE[door]+"，等锁扣弹回去。"
		if not w.preparation.sleep.ready(): return "全队都要回自己的卧室上床。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D3-05": return
	var s=c.model.data.five_day.world.reinforcement; var key=task.get_slice("_",0)
	if task=="materials": s.materials=true
	elif task.ends_with("_check"): s.doors[key].inspected=true
	elif task.ends_with("_fit"):
		s.doors[key].fitted=true
		s.doors[key].phase="fitted"
	elif task in DOORS: s.doors[task].locked=true
	elif task=="weakness":
		# Q may already have exposed the glass before the fourth door.
		# Do not take another shot from the last door or from a later save.
		if not s.has("rear_photo_pending"): expose_glass()
		s.glass_checked=true; s.erase("rear_photo_pending")
	elif task=="release":
		w.Rules.evidence(c.model,"release_detail","车库外 · 卷帘锁罩","卷帘已经落到底。外面的旧锁罩却锈穿了。")
		s.release_checked=true

func expose_glass():
	w.Rules.evidence(c.model,"rear_detail","后门 · 玻璃边锁扣","门框已经固定。锁扣旁边只隔着一层玻璃。")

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
	if not physical.live(p) or p.focus_blocked or (p.local and c.game.ui_block) or not physical.aimed(p,c.targets.get(REAR_FRAME)): return false
	c.model.data.five_day.world.reinforcement["rear_photo_pending"]=true
	expose_glass()
	return true

func inputs(delta: float,held: Dictionary):
	var f=c.model.data.five_day
	var s=f.world.get("reinforcement",{})
	if s.is_empty(): return
	# Finished reinforcement is permanent; the resident's latch is reversible.
	# A normal opening releases it, and a fully closed leaf re-engages it.
	# The outside release inspection must remain reachable after four-door work.
	for key in DOORS:
		if f.get("doors",{}).get(key,{}).get("reinforced",false):
			var gap=opening(key)
			s.doors[key].locked=not c.model.flag(DOORS[key]+"_open") and gap>=0 and gap<.025
	if f.event!="D3-05": return
	for id in held.keys():
		var task=str(held[id].task)
		if not task.ends_with("_fit"): continue
		var key=task.get_slice("_",0)
		if key not in DOORS or not fit_access(key).is_empty(): held.erase(id); continue
		var p=c.game.players.get(id); var target=c.targets["five_frame_"+key]
		if not Items.held(c,int(id),"repair_stock"): held.erase(id); continue
		if not w.interaction.looking(p,target) or not Items.aimed(p,target): held.erase(id); continue
		var work=work_state(key); work.actor=int(id)
		if int(work.stage)<int(WORK_COUNTS[key]):
			work.elapsed=minf(float(WORK_SECONDS[key]),float(work.elapsed)+minf(delta,.25))
			if float(work.elapsed)>=float(WORK_SECONDS[key]):
				work.stage=int(work.stage)+1; work.elapsed=0.0
				c.game.sound.spatial("work",target.global_position,-21)
				place_work_target(key,c.model.data.five_day)
		var hold=f.holds.get(task,{})
		if not hold.is_empty(): hold.progress=3.0 if fit_complete(key) else minf(2.7,3.0*(float(work.stage)+float(work.elapsed)/float(WORK_SECONDS[key]))/float(WORK_COUNTS[key]))
	var changed=false
	for key in DOORS:
		var door=s.doors[key]
		if not door.fitted or f.done.has(key): continue
		# A turned handle, a swinging leaf or an absent pivot cannot catch.
		# Start over if someone pulls it open while the pin is still moving.
		var gap=opening(key)
		if c.model.flag(DOORS[key]+"_open") or gap<0 or gap>=.025:
			door.phase="fitted"; door.erase("seating"); continue
		door.seating=float(door.get("seating",0))+minf(delta,.25)
		if door.seating<SEAT_TIME: continue
		door.phase="seated"
		if w.Rules.settle_latch(c.model,key): changed=true
	if changed: w.commit()

func needs_handle(key: String) -> bool:
	return (key in ["back","shutter"])!=bool(c.public.flags.get(DOORS[key]+"_open",false))

func fitting_block(key: String) -> String:
	var open_first=key in ["back","shutter"]
	if needs_handle(key): return "[ E ] "+str({"front":"合上前门","inner":"合上内门","shutter":"升起卷帘门","back":"拉开后门"}[key])
	var gap=opening(key)
	if gap<0 or (open_first and gap<(.98 if key=="shutter" else .85)) or (not open_first and gap>.025): return "等门停稳"
	if int(Items.owned(c.public,c.game.local_player.peer_id).get("repair_stock",0))<=0: return "需要一组门框配件"
	return ""

func hint(target: String) -> String:
	if c.public.five_day.event!="D3-05" or not target.begins_with("five_frame_"): return ""
	var key=target.trim_prefix("five_frame_")
	if key not in DOORS: return ""
	var f=c.public.five_day
	if f.done.has(key) or not f.done.has(key+"_check"): return ""
	if f.done.has(key+"_fit"):
		return "[ E ] "+("降下卷帘门" if key=="shutter" else "关门") if c.public.flags.get(DOORS[key]+"_open",false) else "锁扣回弹中"
	var block=fitting_block(key)
	return block if not block.is_empty() else "[ 按住 E ] "+w.Rules.action_words(c.public,w.Rules.find_task(c.public,key+"_fit"))

func prepare(target: String,task: Dictionary) -> bool:
	var key=str(task.id).get_slice("_",0)
	var block=fitting_block(key)
	if not block.is_empty():
		if needs_handle(key): c.request_door(DOORS[key],target)
		else: c.message(block,1.5,"activity")
		return true
	var p=c.game.local_player
	if p.inventory.equipped!="repair_stock" or p.inventory.busy(p):
		if p.inventory.equipped!="repair_stock": c.campaign_inventory.equip("repair_stock")
		w.local_hold=task.id; w.hold_event="D3-05"; w.pulse=0
		return true
	return false

func stowed(day: Dictionary,key: String) -> bool:
	return key=="garage_rear" and day.event=="D3-05" and not day.world.get("reinforcement",{}).is_empty()

func door_intercept(id: int,key: String) -> bool:
	if not w.enabled() or not stowed(c.model.data.five_day,key): return false
	c.send_message(id,"后侧卷帘已收好。去车库正门和通往室内的小门。")
	return true

func visuals():
	if not is_instance_valid(props): return
	# These work surfaces overlap the actual doors. Keep a station for
	# the whole visit that uses it (including the optional detail photo),
	# not for unrelated knocks, journeys or the replacement hardware.
	if work_event!=c.public.five_day.event:
		work_event=c.public.five_day.event
		var sites={}
		for task in w.Rules.current(c.public).get("tasks",[]): sites[task.station]=true
		for station in BINDINGS:
			c.targets[BINDINGS[station]].collision_layer=4 if sites.has(station) and work_event!="D3-06" else 0
	var s=c.public.five_day.get("world",{}).get("reinforcement",{}); props.visible=not s.is_empty()
	if work_event=="D3-05" and not s.is_empty():
		if not is_instance_valid(crate):
			crate=Chest.new()
			crate.set_up(props,Space.point(c,"A02",Chest.DECK))
		crate.sync(s.materials,float(c.public.total_time),c.game.sound)
		var layer=0 if s.materials else 4
		if c.targets.five_repair_crate.collision_layer!=layer: c.targets.five_repair_crate.collision_layer=layer
	elif is_instance_valid(crate):
		props.remove_child(crate)
		crate.queue_free()
		crate=null
	if s.is_empty():
		inserts.clear()
		return
	var player=c.game.local_player
	var lighting=c.public.five_day.event=="D3-05" and Items.live(player) and player.camera.current and player.inventory.equipped=="repair_stock" and not c.game.ui_block
	clip_light.visible=false
	inserts.sync(c,c.public.five_day,opening("back")<.025,clip_light)
	for key in DOORS:
		var door=s.doors[key]; var work=door.get("work",{}); var progress=1.0 if door.fitted else 0.0
		if not work.is_empty(): progress=1.0 if door.fitted else clampf((float(work.stage)+float(work.elapsed)/float(WORK_SECONDS[key]))/float(WORK_COUNTS[key]),0,1)
		place_work_target(key,c.public.five_day)
		for index in bolts[key].size():
			var bolt=bolts[key][index]
			var amount=clampf(progress*2-float(index%2),0,1) if key in ["front","shutter"] else progress
			bolt.node.visible=amount>0
			Receivers.seat(bolt,amount)
		if hardware.has(key):
			for index in hardware[key].size():
				var node=hardware[key][index]; var amount=clampf(progress*2-index,0,1) if key=="shutter" else progress
				node.visible=amount>0
				if key=="shutter":
					var night=c.public.five_day.world.get("night",{})
					if work_event=="D3-06" and night.get("broken",false):
						amount=1.-smoothstep(.01,.16,opening(key)) if night.get("shutter_manual",false) else 0.
					Receivers.close_arm(node,amount)
				elif key=="inner":
					if is_instance_valid(inner_keeper):
						fit_inner_latch(node)
						inner_keeper.visible=node.visible
					seat_inner(node,progress)
				elif key=="back":
					var plate_rotation=node.rotation; plate_rotation.y=-.45*(1-amount)
					if node.rotation!=plate_rotation: node.rotation=plate_rotation
		drivers[key].sync(self,key,work,progress)
		var mark=marks[key]
		var working=c.public.five_day.event=="D3-05" and s.materials
		var locked=bool(door.locked)
		if working and previous_latches.has(key) and not previous_latches[key] and locked:
			c.game.sound.spatial("battery_insert",c.targets["five_frame_"+key].global_position,-14)
		previous_latches[key]=locked
		var operated=drivers[key].operator_id>0
		mark.visible=working and not operated and not c.public.five_day.done.has(key)
		if mark.visible or operated:
			var point=c.targets["five_frame_"+key].position
			var inwards=Vector3.RIGHT if key=="inner" else Vector3.BACK if key=="back" else Vector3.FORWARD
			mark.position=point+inwards*(.17 if key=="front" else .07)
			var offset=clampf(float(door.get("seating",0))/SEAT_TIME,0,1)
			mark.scale=Vector3.ONE*(1-.75*offset)
			if lighting and w.interaction.looking(player,c.targets["five_frame_"+key]):
				var cam=player.camera
				clip_light.global_position=cam.global_position+cam.global_basis*Vector3(.09,-.10,-.16)
				clip_light.look_at(mark.global_position)
				clip_light.visible=true

func seat_inner(node: Node3D,progress: float):
	var damage=c.public.five_day.get("doors",{}).get("inner",{}).get("damage","")
	var repair=w.night.progress("bolt") if damage=="bolt" else 0.
	var pin=node.get_node("SlidingPin")
	var handle=node.get_node("ReleaseHandle")
	pin.visible=damage!="bolt" or repair>0.
	handle.visible=pin.visible
	# Align the replacement just outside the two saddles, push through
	# the keeper, then swing its handle down into the detent.
	var offer=1.-smoothstep(.03,.39,repair) if repair>0. else 0.
	var push=smoothstep(.45,.82,repair) if repair>0. else clampf(progress*2.-1.,0.,1.)
	var lift=1.-smoothstep(.82,.98,repair) if repair>0. else 0.
	var offset=.12*(1.-push)+.12*opening("inner")
	var shift=.025-offset if is_instance_valid(inner_keeper) else offset
	var at=Vector3(shift,.025-.12*offer,.06+.21*offer)
	var turn=Basis(Vector3.RIGHT,.228+1.34*lift)
	if pin.position==at and handle.basis==turn: return
	pin.position=at
	handle.basis=turn
	handle.position=pin.position+Vector3(.028,0,0)+turn*Vector3(0,.025,.0045)

func hand_contact(p) -> Node3D:
	if not is_instance_valid(props) or not props.is_visible_in_tree(): return null
	if w.hold_event!="D3-05" or not str(w.local_hold).ends_with("_fit"): return null
	# The final kit leaves the bag on the authority tick. Do not re-grip
	# its socket during the short wait for the presentation update.
	if p.inventory.equipped!="repair_stock" or w.local_hold in c.public.five_day.done: return null
	var part=drivers.get(str(w.local_hold).get_slice("_",0))
	if not is_instance_valid(part) or part.operator_id!=p.peer_id: return null
	return part.contact if is_instance_valid(part.contact) and part.contact.is_visible_in_tree() else null

# Small, light-catching corner marks at the actual changing socket. They
# share depth with the house so they can't be seen through a wall.
func make_marker(key: String) -> Node3D:
	var holder=Node3D.new(); holder.name="Guide_"+key; props.add_child(holder)
	holder.rotation.y=PI if key in ["front","shutter"] else PI/2 if key=="inner" else 0
	var paint=StandardMaterial3D.new(); paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color("ffbd73"); paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	for side in [-1,1]:
		for axis in [-1,1]:
			var tick=MeshInstance3D.new(); holder.add_child(tick); tick.material_override=paint
			var mesh=BoxMesh.new(); mesh.size=Vector3(.042,.007,.003); tick.mesh=mesh
			tick.position=Vector3(side*.067,axis*.016,0); tick.rotation.z=side*axis*PI/4
			tick.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder

func dialogue(task: String) -> String:
	# Let the work be heard. Only the two photo callbacks have a speaker.
	if task=="weakness": return "玻璃边上的锁扣还露着。"
	if task=="release": return "外头的锁罩已经锈穿了。"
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
		"front": at=Vector3(-13.362 if stage==0 else -12.358,1.54,-19.195); approach=Vector3(at.x,.57,-20.1)
		"back": at=Vector3(-8.155,1.268,-30.987); approach=Vector3(-8.4,.57,-29.9)
		"shutter": at=Vector3(-18.22 if stage==0 else -14.79,.47,-19.42); approach=Vector3(at.x-(.4 if stage==1 else 0.0),.4,-20.25)
		"inner": at=Vector3(-12.76,1.13,-25.32 if stage==0 else -25.19); approach=Vector3(-11.95,.57,-25.32)
	var target_position=inner_work_site(stage) if key=="inner" and is_instance_valid(inner_keeper) else Space.point(c,"A02",at)
	if target.position!=target_position: target.position=target_position
	target.set_meta("approach",Space.point(c,"A02",approach)); target.set_meta("title",WORK_TITLES[key][stage])

func claim_work(event: String,task: String,who: Dictionary):
	# A teammate can take over a released fitting without spending another kit.
	if event!="D3-05" or not task.ends_with("_fit"): return
	var hold=c.model.data.five_day.holds.get(task,{}); var id=int(who.get("id",0)); var primary=int(hold.get("actor",0))
	if hold.is_empty() or id<=0 or primary==id or w.request_context(id,str(who.station)).is_empty(): return
	var previous=w.inputs.get(primary,{})
	var live=c.game.players.has(primary) and previous.get("held",false) and previous.get("task","")==task and float(c.model.data.total_time)-float(previous.get("at",-1))<=.3
	if live and not w.request_context(primary,str(who.station)).is_empty(): return
	hold.actor=id; w.inputs.erase(primary)
