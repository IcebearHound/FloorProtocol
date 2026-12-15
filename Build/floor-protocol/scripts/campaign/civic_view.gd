extends RefCounted
const Rules=preload("res://scripts/campaign/civic_jobs.gd")
const SPEAKERS={"hospital_reception":"Buildings/Hospital/接诊护士","hospital_pharmacy":"Buildings/Hospital/药师陈姐","diner_service":"Buildings/Diner/餐厅老板","laundry_service":"Buildings/Laundry/洗衣房店员","gas_service":"Buildings/GasStation/加油站值班员","civic_security":"Buildings/SecurityBooth/门卫老许","civic_water":"Buildings/UtilityRoom/设备管理员","civic_abandoned":"Buildings/AbandonedHouse/旧屋看护人","civic_park":"District/PocketPark/园艺管理员"}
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
	var handled=false
	if key=="hospital_pharmacy": c.heading("药师陈姐 / 医院药房"); c.option("咨询药品与救援用品","civic_info","",key)
	for job in Rules.JOBS:
		if Rules.JOBS[job].giver!=key: continue
		c.heading(Rules.JOBS[job].speaker); c.paragraph(Rules.JOBS[job].brief)
		c.option("委托 / 交接与领取奖励","civic_visit",job,key); handled=true
	for item in Rules.SALES.get(key,[]):
		var definition=c.campaign_inventory.Catalog.DEFINITIONS[item]
		c.option("购买 "+definition.name+" · ¥"+str(definition.price)+"  "+c.campaign_inventory.Catalog.Food.benefit(item),"civic_buy",item,key); handled=true
	var parsed=Rules.parse_target(key)
	if not parsed.is_empty(): c.option(Rules.verb(parsed[0],parsed[1]),"civic_work",key,key); handled=true
	return handled
func update(c):
	if not c.Layout.active(c): return
	var next=[c.map.get_instance_id(),c.public.get("revision",0),c.public.stage,c.public.day]
	if signature==next: return
	signature=next
	if map_id!=c.map.get_instance_id():
		map_id=c.map.get_instance_id(); props.clear(); seen.clear()
		var root=c.map.get_node_or_null("CivicJobs")
		if root: props=root.get_children()
		# People introduce themselves during approach/dialogue. Leave physical
		# lettering (opening hours, clinic signs and door numbers) in place.
		for path in SPEAKERS.values():
			var speaker=c.map.get_node_or_null(path)
			if not speaker: continue
			for child in speaker.get_children():
				if child is Label3D and child.text==speaker.get_meta("display_name",""):
					child.hide()
	for holder in props:
		var key=str(holder.get_meta("job")); var index=int(holder.get_meta("step")); var mode=Rules.JOBS[key].mode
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
