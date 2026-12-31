extends RefCounted
const Rules=preload("res://scripts/campaign/civic_jobs.gd")
const Windows=preload("res://scripts/campaign/clinic_windows.gd")
const Fittings=preload("res://scripts/campaign/registry_fittings.gd")
const SPEAKERS={Windows.FEE:Windows.HALL+"/"+Windows.CASHIER,
	Windows.DRAW:Windows.TESTS+"/"+Windows.TECH,
	Windows.LAB:Windows.TESTS+"/"+Windows.ANALYST,
	"hospital_reception":"Buildings/Hospital/接诊护士","hospital_pharmacy":"Buildings/Hospital/药师陈姐","diner_service":"Buildings/Diner/餐厅老板","laundry_service":"Buildings/Laundry/洗衣房店员","gas_service":"Buildings/GasStation/加油站值班员","civic_security":"Buildings/SecurityBooth/门卫老许","civic_water":"Buildings/UtilityRoom/设备管理员","civic_abandoned":"Buildings/AbandonedHouse/旧屋看护人","civic_park":"District/PocketPark/园艺管理员"}
var map_id=0
var props=[]
var seen={}
var signature=[]
func face(c,key: String) -> Dictionary:
	if not c.Layout.active(c) or not SPEAKERS.has(key): return {}
	var npc=c.map.get_node_or_null(SPEAKERS[key])
	if not npc: return {}
	for avatar in npc.get_children():
		if avatar.get_script()!=preload("res://scripts/staff_avatar.gd") or not avatar.skeleton: continue
		var rig=avatar.skeleton
		for bone in rig.get_bone_count():
			if avatar.Motion.tag(rig.get_bone_name(bone))=="head":
				return {"position":rig.to_global(rig.get_bone_global_pose(bone).origin)+Vector3.UP*.09,"name":npc.get_meta("display_name","")}
	return {}
func reset():
	for holder in props:
		if is_instance_valid(holder) and holder.has_meta("effect_tween"):
			var tween=holder.get_meta("effect_tween")
			if is_instance_valid(tween): tween.kill()
	map_id=0; props.clear(); seen.clear(); signature=[]
func panel(c,key: String) -> bool:
	if (key==Windows.FRONT or key in Windows.INQUIRIES) and c.targets.has(Windows.FEE):
		Windows.options(c,key)
		if key!=Windows.FRONT or c.five_day.enabled(): return true
	if c.five_day.enabled() and key in [Rules.Archive.KEEP,Rules.Archive.ROOM,Rules.Archive.DESK]:
		Rules.Archive.options(c,key)
		return true
	var handled=false
	if c.five_day.enabled() and Rules.Ticket.STAFF.has(key):
		var person=Rules.Ticket.STAFF[key]
		c.paragraph(person[1])
		c.option(person[4 if Rules.Ticket.seen(c.public,key) else 2],"civic_info","counter",key)
		if key=="hospital_pharmacy":c.option("哪些东西能救急？","civic_info","",key)
		if key==Windows.RX and c.targets.has(Windows.FEE): Windows.options(c,key)
		return true
	if key=="hospital_pharmacy":
		c.paragraph("是自己受伤了，还是替同伴备着？")
		c.option("哪些东西能救急？","civic_info","",key)
		if c.targets.has(Windows.FEE): Windows.options(c,key)
		return true
	for job in Rules.JOBS:
		if Rules.JOBS[job].giver!=key: continue
		var assignment=Rules.state(c.public,job)
		var spec=Rules.JOBS[job]
		c.heading(spec.speaker)
		if assignment.is_empty():
			c.paragraph(Rules.STOPS[job][0])
			c.option("我来帮忙  ·  ¥%d 和%s"%[spec.reward,c.campaign_inventory.Catalog.title(spec.item)],"civic_visit",job,key)
		elif assignment.paid:
			c.paragraph(Rules.Voice.CIVIC[job].repeat)
		elif assignment.step==2:
			c.paragraph("辛苦了！东西和工钱都给你留好了。")
			c.option("收下 ¥%d 和%s"%[spec.reward,c.campaign_inventory.Catalog.title(spec.item)],"civic_visit",job,key)
		else:
			c.paragraph(Rules.label(c.public,job)+"。")
			c.option("再说一遍，要怎么做？","civic_visit",job,key)
		handled=true
	var parsed=Rules.parse_target(key)
	if not parsed.is_empty(): c.option(Rules.verb(parsed[0],parsed[1]),"civic_work",key,key); handled=true
	return handled
func update(c):
	if not c.Layout.active(c): return
	var next=[c.map.get_instance_id(),c.public.get("revision",0),c.public.stage,c.public.day,Windows.outpatient(c.public)]
	if signature==next: return
	signature=next
	preload("res://scripts/campaign/park_lodges.gd").notices(c.map,c.public,Rules.state(c.public,"park"),Rules.open(c.public))
	if map_id!=c.map.get_instance_id():
		map_id=c.map.get_instance_id(); props.clear(); seen.clear()
		Windows.install(c)
		var root=c.map.get_node_or_null("CivicJobs")
		if root: props=root.get_children()
		if c.five_day.enabled(): Fittings.open_shop(c)
		# People introduce themselves during approach/dialogue. Leave physical
		# lettering (opening hours, clinic signs and door numbers) in place.
		for path in SPEAKERS.values():
			var speaker=c.map.get_node_or_null(path)
			if not speaker: continue
			for child in speaker.get_children():
				if path==SPEAKERS.diner_service and child.get_script()==preload("res://scripts/staff_avatar.gd"):
					preload("res://scripts/campaign/diner_shift.gd").uniform(child)
				if child is Label3D and child.text==speaker.get_meta("display_name",""):
					child.hide()
	Windows.shift(c)
	for holder in props:
		var key=str(holder.get_meta("job")); var index=int(holder.get_meta("step")); var mode=Rules.JOBS[key].mode
		if key==Rules.Archive.NAME and c.five_day.enabled():
			Fittings.sync(c,holder,index==0)
			continue
		var accepted=not Rules.state(c.public,key).is_empty()
		holder.visible=accepted
		for collider in holder.find_children("*","CollisionObject3D",true,false):
			if not collider.has_meta("quest_layer"): collider.set_meta("quest_layer",collider.collision_layer)
			collider.collision_layer=int(collider.get_meta("quest_layer")) if accepted else 0
		var progress=int(Rules.state(c.public,key).get("step",0)); var prop=holder.get_node("Prop")
		var id=key+str(index); var previous=int(seen.get(id,-1)); var changed=previous>=0 and previous<=index and progress>index; seen[id]=progress
		var done=progress>index
		if previous>progress and holder.has_meta("effect_tween"):
			var running=holder.get_meta("effect_tween")
			if is_instance_valid(running): running.kill()
		if not prop.has_meta("initial_transform"): prop.set_meta("initial_transform",prop.transform)
		if changed and done:
			var actor=c.game.players.get(int(Rules.state(c.public,key).get("actor",0)))
			if actor: actor.avatar.play_action("interact",.65)
		if mode=="carry": prop.visible=progress==0 if index==0 else progress==2
		elif mode=="clean":
			if changed and done:
				prop.set_meta("cleaning",true)
				var tween=holder.create_tween(); holder.set_meta("effect_tween",tween); tween.tween_property(prop,"position",Vector3(0,.1,-.65),.45); tween.parallel().tween_property(prop,"scale",Vector3.ONE*.02,.45); tween.tween_callback(func(): prop.hide(); prop.set_meta("cleaning",false))
			elif not done: prop.transform=prop.get_meta("initial_transform"); prop.set_meta("cleaning",false); prop.show()
			elif not prop.get_meta("cleaning",false): prop.hide()
		else:
			var valve=holder.get_node("Valve"); var indicator=holder.get_node("Indicator")
			if changed and done:
				var tween=holder.create_tween(); holder.set_meta("effect_tween",tween); tween.tween_property(valve,"rotation:z",PI/2,.5)
			elif not done: valve.rotation.z=0
			elif not valve.has_meta("completed"): valve.rotation.z=PI/2
			valve.set_meta("completed",done)
			indicator.material_override.albedo_color=Color("6ca984") if done else Color("b79943")
		var area=holder.get_node("Action"); area.collision_layer=4 if accepted and not done and Rules.open(c.public) else 0
