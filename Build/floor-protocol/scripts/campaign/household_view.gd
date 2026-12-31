extends Node
var chapter
var map_id=0
var cargo_root: Node3D
var cargo_area: Area3D
var courier: Node3D
var security_guard: Node3D
var cargo_label: Label3D
var cargo_model: Node3D
var cargo_art=""
var lamps=[]
var apartment_lamps=[]
var blackout_seen=false
var cargo_audio={}
var job_signature=[]
var counter_cards
const Tasks=preload("res://scripts/campaign/household_tasks.gd")

func panel(key: String):
	var c=chapter; var v=c.public; var t=v.get("home_tasks",{})
	if v.stage!="home": return
	match key:
		"diagram_home":
			c.heading("入户配电图")
			c.paragraph("楼道照明维修隔离："+Tasks.CIRCUITS[int(v.seed)%3]+"。\n隔离回路 → 更换熔断片 → 合闸试灯。")
			c.option("记录接线图，供队员远端复查","home_diagram")
		"power_home":
			c.heading("楼道配电箱")
			if v.day>=2 and not t.get("lamp_fixed",false):
				c.paragraph("测试灯："+("已熄灭 · 可以更换熔断片" if t.get("isolated",false) else "微亮 · 回路尚未隔离"))
				for i in range(3): c.option("隔离 "+Tasks.CIRCUITS[i],"home_isolate",str(i))
				c.option("更换熔断片 · 维修材料 ×1","home_replace")
				c.option("合闸试灯 / 确认修复","home_reset")
			c.paragraph("当前负载 %.2f / 秒，备用供电约可持续 %s 秒。市电正常时不消耗储备。"%[Tasks.power_rate(v),ceili(float(v.power)/Tasks.power_rate(v))])
			for mode in ["cameras","hallway","balanced"]:
				c.option({"cameras":"只保监控 · 楼道灯熄灭","hallway":"只保照明 · 监控停止更新","balanced":"照明与监控同时供电"}[mode],"home_load",mode)
		"shop":
			if v.day in [3,4,5]:
				c.heading("最后配送 / 整箱饮水")
				c.paragraph("三份装饮水 ¥3，需要一人搬回厨房；第 5 天后停止发货。")
				c.option("领取本户饮水箱","home_water")
		"pantry":
			if v.get("cargo",{}).get("item","")=="water":
				c.option("把手中的饮水箱搬入共用库存","home_unload")
				c.option("转入社区储备 · 放弃自用，返还 ¥1 运费","home_donate")
		"errand_cargo":
			c.heading("放在地上的货物")
			c.option("接手搬运 · 按 G 放下","home_pickup")

func update():
	var c=chapter
	# A restored or teammate-completed job can change without a local ray.
	c.actions.refresh_fuel_directions()
	if c.map_kind!="home" or not is_instance_valid(c.map): return
	var v=c.public; var t=v.get("home_tasks",{})
	if map_id!=c.map.get_instance_id():
		map_id=c.map.get_instance_id()
		counter_cards=preload("res://scripts/campaign/service_counter_cards.gd").new()
		# Establish the restored state before any local or remote action sounds.
		cargo_audio=cargo_signature(v.get("cargo",{}))
		apartment_lamps.clear(); blackout_seen=false
		lamps=c.map.get_children().filter(func(node): return node is Light3D)
		if c.Layout.active(c): lamps=c.map.find_children("*","Light3D",true,false).filter(func(n):return n.get_meta("circuit","") in ["hallway","shop"])
		var apartment=c.map.get_node_or_null("Buildings/NPCResidence")
		if apartment:
			apartment_lamps=apartment.find_children("*","Light3D",true,false)
		cargo_root=Node3D.new(); cargo_root.name="CarriedCargo"; c.map.add_child(cargo_root)
		cargo_root.add_to_group("travelling_prop")
		cargo_model=load("res://scripts/asset_library.gd").new().place(cargo_root,"district/CopyPaperBox",Vector3.ZERO,.30,1,0,false); cargo_art="default"
		cargo_label=Label3D.new(); cargo_label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); cargo_label.font_size=24; cargo_label.pixel_size=.003; cargo_label.position=Vector3(0,.26,.27); cargo_root.add_child(cargo_label)
		cargo_area=Area3D.new(); cargo_area.position=Vector3(0,.28,0); cargo_area.collision_layer=4; cargo_area.collision_mask=0; cargo_root.add_child(cargo_area)
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.65,.6,.65); cargo_area.add_child(shape)
		cargo_area.set_meta("campaign_target","errand_cargo"); cargo_area.set_meta("title","货物 / 接手搬运")
		if c.Layout.active(c):
			courier=c.map.get_node("Buildings/ParcelStation/驿站小方")
			security_guard=c.map.get_node("Buildings/SecurityBooth/门卫老许")
		else:
			courier=load("res://scripts/staff_avatar.gd").new(); c.map.add_child(courier); courier.build(false,3,"cast/psx/Character_08")
			var station=c.map.get_node_or_null("District/Courier")
			courier.position=c.map.to_local(station.global_position) if station else Vector3(10.7,0,5.15); courier.rotation.y=station.rotation.y if station else 0
		var guard_station=c.map.get_node_or_null("EntranceLobby/GuardPosition")
		if guard_station:
			security_guard=load("res://scripts/staff_avatar.gd").new(); security_guard.name="LobbySecurityGuard"; c.map.add_child(security_guard); security_guard.build(false,1,"characters/security")
			security_guard.position=c.map.to_local(guard_station.global_position); security_guard.rotation.y=guard_station.rotation.y
	if is_instance_valid(security_guard): security_guard.visible=v.stage in ["home"]
	var cargo=v.get("cargo",{})
	cargo_root.visible=not cargo.is_empty() and v.stage=="home"
	if cargo_root.visible:
		var art=str(cargo.item) if cargo.item=="water" or str(cargo.item).begins_with("civic:") else "default"
		if art!=cargo_art:
			cargo_model.free(); cargo_art=art
			var template=c.map.get_node_or_null("CivicJobs/"+art.trim_prefix("civic:")+"0/Prop") if art!="default" else null
			cargo_label.visible=art!="water"
			if art=="water":
				cargo_model=preload("res://scripts/campaign/spring_trio.gd").new().fill()
				cargo_root.add_child(cargo_model)
			elif template:
				cargo_model=template.duplicate(); cargo_root.add_child(cargo_model); cargo_model.show()
			else: cargo_model=load("res://scripts/asset_library.gd").new().place(cargo_root,"district/CopyPaperBox",Vector3.ZERO,.30,1,0,false)
		cargo_label.text="101 · 代收件"
		if str(cargo.item).begins_with("civic:"): cargo_label.text=c.State.Civic.JOBS.get(str(cargo.item).trim_prefix("civic:"),{}).get("parcel","委托物资")
		var xyz=cargo.position; cargo_root.position=Vector3(xyz[0],xyz[1],xyz[2])
		if int(cargo.get("holder",0))!=0:
			var p=c.game.players.get(int(cargo.holder))
			if p:
				cargo_root.visible=p.held_item.shows("cargo")
				cargo_root.position=c.map.to_local(p.avatar.to_global(Vector3(0,.60 if p.crouching else .96,.33)))
				cargo_root.position.y-=.4*p.held_item.lowered
				cargo_root.rotation.y=p.yaw
			cargo_area.collision_layer=0; c.targets.erase("errand_cargo")
		else:
			cargo_area.collision_layer=4; c.targets.errand_cargo=cargo_area
	else:
		cargo_area.collision_layer=0; c.targets.erase("errand_cargo")
	update_cargo_audio(cargo,v.stage=="home")
	# The ordinary campaign closes this service after day two. The five-day
	# community stock appointment still needs the same real counter on day four,
	# including supplemental cameras for residents who join during preparation.
	var community_collection=c.State.FiveDay.active(v) and v.five_day.event=="D4-02"
	courier.visible=v.stage=="home" and (v.day<=2 or community_collection)
	if c.targets.has("parcel_desk"): c.targets.parcel_desk.collision_layer=4 if courier.visible else 0
	if c.Layout.active(c): counter_cards.update(c,courier.visible,community_collection)
	update_jobs()
	var parcel=c.map.get_node_or_null("ParcelAtDesk")
	if parcel: parcel.visible=t.get("manifest",false) and v.stage=="home" and v.day==1 and not t.get("parcel_done",false) and cargo.get("item","")!="parcel"
	var delivered=c.map.get_node_or_null("ParcelAt302")
	if delivered: delivered.visible=t.get("parcel_done",false)
	var outage=Tasks.evening(v) or (c.Layout.active(c) and not c.home_lighting.powered(v))
	if outage!=blackout_seen:
		blackout_seen=outage
		c.game.sound.spatial("switch",c.game.local_player.global_position+Vector3(0,2,1),-18)
	for lamp in apartment_lamps:
		# Visibility preserves authored energies and the existing repair controller.
		if lamp.visible==outage: lamp.visible=not outage
	for lamp in lamps:
		if not lamp is Light3D or v.stage!="home": continue
		if lamp.get_meta("circuit","")=="shop":
			if lamp.visible==outage: lamp.visible=not outage
		elif lamp.get_meta("circuit","")=="hallway":
			var repaired=v.day==1 or t.get("lamp_fixed",false)
			var powered=v.day<4 or (v.power>0 and t.get("power_route","balanced")!="cameras")
			var energy=0.0 if outage else .55 if repaired and powered else .035 if powered and not t.get("isolated",false) else 0.0
			# Light setters dirty renderer state even when the energy is unchanged.
			if not is_equal_approx(lamp.light_energy,energy):
				lamp.light_energy=energy
				if lamp.has_meta("display_backlight"): lamp.get_meta("display_backlight").set_shader_parameter("backlight",energy)
		elif v.day>=4 and not is_equal_approx(lamp.light_energy,.06): lamp.light_energy=.06

func cargo_signature(cargo: Dictionary) -> Dictionary:
	return {"item":str(cargo.get("item","")),"holder":int(cargo.get("holder",0))}

func update_cargo_audio(cargo: Dictionary,in_home: bool):
	var current=cargo_signature(cargo); var previous=cargo_audio; cargo_audio=current
	if not in_home or previous.is_empty() or current==previous: return
	var cue=""
	if not current.item.is_empty() and current.holder!=0 and (current.holder!=previous.holder or current.item!=previous.item): cue="cargo_pickup"
	elif not current.item.is_empty() and current.item==previous.item and previous.holder!=0 and current.holder==0: cue="cargo_place"
	elif current.item.is_empty() and not previous.item.is_empty() and previous.holder!=0: cue="cargo_store"
	if not cue.is_empty(): preload("res://scripts/world_interaction_audio.gd").play(chapter,cargo_root,cue)

func update_jobs():
	var c=chapter; var jobs=c.map.get_node_or_null("NeighborhoodJobs")
	if not jobs: return
	var service_open=c.State.Jobs.open(c.public)
	var ready_at=float(c.State.Jobs.state(c.public,"laundry").get("ready_at",0))
	var remaining=ceili(maxf(0.,ready_at-float(c.public.get("total_time",0))))
	# The authored props are static. Rescan their collision subtrees only
	# when a row changes, its service opens/closes or a displayed second ticks.
	# Snapshot nested progress: the host can append to completed in place.
	var rows=jobs.get_children()
	var signature=[rows,c.public.get("neighbor_jobs",{}),service_open,remaining]
	if signature==job_signature: return
	job_signature=signature.duplicate(true)
	for n in rows:
		if not n.has_meta("job"): continue
		var key=str(n.get_meta("job")); var step=int(n.get_meta("step"))
		var job=c.State.Jobs.state(c.public,key); var accepted=job.get("accepted",false)
		n.visible=accepted
		var layers={}
		for collider in n.find_children("*","CollisionObject3D",true,false):
			if not collider.has_meta("quest_layer"): collider.set_meta("quest_layer",collider.collision_layer)
			layers[collider]=int(collider.get_meta("quest_layer")) if accepted else 0
		var done=step in job.get("completed",[])
		var mode=str(n.get_meta("completion","hide"))
		if mode=="hide": n.get_node("Prop").visible=not done
		elif mode=="shelve":
			var prop=n.get_node("Prop"); var at: Vector3=n.get_meta("shelved") if done else Vector3.ZERO
			if prop.position!=at: prop.position=at
		var complete=n.get_node_or_null("Complete")
		if complete: complete.visible=done
		var area=n.get_node("Action"); var action_layer=4 if accepted and not done and service_open else 0
		if key=="laundry":
			var next=job.get("completed",[]).size()
			action_layer=4 if accepted and step==next and service_open else 0
			if complete and step==1:
				complete.visible=next==2
				complete.text="清洗 %s 秒"%remaining if remaining>0 else "清洗完成 · E 取回"
		# Resolve the action override before notifying physics. A completed or
		# suspended job must not briefly re-enable its interaction every frame.
		layers[area]=action_layer
		for collider in layers:
			if collider.collision_layer!=layers[collider]: collider.collision_layer=layers[collider]
