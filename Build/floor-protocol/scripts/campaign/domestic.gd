extends RefCounted
## Host-only household transactions. All stock is conserved and saveable.
static func flags(v: Dictionary,house: String="HouseA") -> Dictionary:
	return v.flags if house=="HouseA" else v.get("house_flags",{}).get(house,{"radio_location":"living"})
static func radio_location(v: Dictionary,house: String="HouseA") -> String:
	# Older saves already had a fixed bathroom receiver.
	return flags(v,house).get("radio_location","bathroom")
static func permitted(action: String,value: String,station: String) -> bool:
	if action=="fridge": return station=="fridge" and preload("res://scripts/campaign/fridge_storage.gd").permitted(value)
	if action=="radio": return (station=="portable_radio" and value=="pickup") or (station=="pipe" and value in ["place","pack"])
	return action=="block_power" and station=="power_block_b" and value=="toggle"
static func act(s,action: String,value: String,house: String="HouseA") -> String:
	if s.data.stage not in ["home"]: return "现在无法操作住宅设备。"
	if house not in ["HouseA","HouseB"]: return "住所不存在。"
	if house=="HouseB":
		if not s.data.has("house_flags"): s.data.house_flags={}
		if not s.data.house_flags.has(house): s.data.house_flags[house]={"radio_location":"living"}
	var f=flags(s.data,house)
	if action=="reinforce" and house=="HouseB" and s.data.stage=="home":
		var count=int(f.get("reinforcement",0))
		if count>=3: return "B 栋门框已达到可加固上限。"
		if not s.spend("parts"): return "缺少维修材料。"
		f.reinforcement=count+1; f.door_health=float(f.get("door_health",100))+35; return "已加固 B 栋入户门。"
	if action=="cache": return preload("res://scripts/campaign/emergency_storage.gd").act(s,value,f)
	if action=="fridge": return preload("res://scripts/campaign/fridge_storage.gd").act(s,value,f)
	if action=="radio":
		var location=radio_location(s.data,house)
		if value=="pickup" and location=="living": f.radio_location="packed"; return "收音机已放入背包。选中拿出，对准卫生间联络点按 E 放置。"
		if value=="place" and location=="packed": f.radio_location="bathroom"; return "收音机已放在卫生间洗衣机顶面，后续可选择无线联络。"
		if value=="pack" and location=="bathroom" and s.data.stage=="home": f.radio_location="packed"; return "已收起收音机。"
		return "收音机的位置已改变，请查看当前状态。"
	if action=="block_power":
		f.block_b_off=not f.get("block_b_off",false); return "二栋公共照明已断开。" if f.block_b_off else "二栋公共照明已接通。"
	return "没有这项操作。"
static func panel(c,key: String):
	var house=c.Layout.house_for_key(c.content_station); var f=flags(c.public,house)
	if key=="computer":
		c.paragraph("家用电脑接入已安装的监控。按 Tab 也可打开便携终端。")
		c.build_monitor()
	elif key=="fridge":
		if not c.actions.gathering: preload("res://scripts/campaign/fridge_storage.gd").panel(c,c.content_station)
	elif key=="portable_radio":
		c.paragraph("收音机可提前搬进卫生间。管道联络始终保留为不耗电的备用方式。")
		if radio_location(c.public,house)=="living": c.option("拿起收音机，放入团队背包","radio","pickup")
	elif key=="pipe":
		if radio_location(c.public,house)=="packed": c.option("把背包中的收音机放到联络点","radio","place")
		elif radio_location(c.public,house)=="bathroom" and c.public.stage=="home": c.option("收起收音机","radio","pack")
		elif radio_location(c.public,house)=="living": c.paragraph("收音机还在客厅电视柜上；管道联络不需要它。")
	elif key=="power_block_b":
		c.paragraph("二栋独立配电箱 · 公共照明回路")
		c.option("合闸" if c.public.flags.get("block_b_off",false) else "断开公共照明","block_power","toggle")
# The ledger calls flags() while validating saves, before a house exists.
# Keep room presentation on the field reader and out of per-tick file lookups.
static var Feast: Script:
	get:
		if Feast==null: Feast=load("res://scripts/campaign/return_feast.gd")
		return Feast
static var Shelves: Script:
	get:
		if Shelves==null: Shelves=load("res://scripts/campaign/cold_shelves.gd")
		return Shelves

static func update(c,delta: float):
	if c.map_kind!="home" or not is_instance_valid(c.map): return
	if c.Layout.active(c):
		c.Fruit.sync(c)
		Feast.sync(c,delta)
		for house in c.Layout.HOUSES:
			var h=c.Layout.house_node(c,house); var g=h.get_node("Gameplay"); var f=flags(c.public,house)
			var door=g.get_node_or_null("FridgeDoor")
			if door:
				var angle=move_toward(door.rotation.y,-1.6 if f.get("fridge_open",false) else 0,delta*3)
				if door.rotation.y!=angle: door.rotation.y=angle
			var fan=h.get_node_or_null("DiningRoom/Rotor")
			if fan: preload("res://scripts/campaign/tea_room.gd").coast(fan,c.home_lighting.powered(c.public),delta)
			var cooler=h.get_node_or_null("Icebox")
			if cooler:
				Shelves.update(cooler,f,c.home_lighting.powered(c.public),door.rotation.y)
			else:
				var food=g.get_node_or_null("ChilledFood")
				if food:
					var portions=preload("res://scripts/campaign/fridge_storage.gd").used(preload("res://scripts/campaign/fridge_storage.gd").contents(f))
					for i in food.get_child_count(): food.get_child(i).visible=i<portions
			var portable=g.get_node_or_null("PortableRadio"); var location=radio_location(c.public,house)
			if portable:
				if not portable.has_meta("authored_transform"): portable.set_meta("authored_transform",portable.transform)
				var authored: Transform3D=portable.get_meta("authored_transform")
				# Submit the final pose once, and only when it changes. Resetting to
				# living then moving back dirties every child render/physics instance.
				if location=="bathroom":
					authored.origin+=g.get_node("RadioBathroom").position-g.get_node("RadioLiving").position
					if portable.has_meta("bathroom_yaw"): authored.basis=Basis(Vector3.UP,float(portable.get_meta("bathroom_yaw")))
				if portable.transform!=authored: portable.transform=authored
				portable.visible=location!="packed"
			var area=c.targets.get(c.Layout.scoped(house,"portable_radio"))
			if area: area.collision_layer=4 if location=="living" else 0
			var supplies=g.get_node_or_null("EmergencySupplies")
			if supplies:
				var stock=preload("res://scripts/campaign/emergency_storage.gd").contents(f)
				for i in supplies.get_child_count():
					supplies.get_child(i).visible=int(stock.get("aid" if i==0 else "water",0))>0
		return
	var fridge=c.map.get_node_or_null("Refrigerator")
	if fridge:
		var opened=c.public.flags.get("fridge_open",false)
		var door=fridge.get_node("Door")
		var angle=move_toward(door.rotation.y,-1.8 if opened else 0,delta*3)
		if door.rotation.y!=angle: door.rotation.y=angle
		fridge.get_node("InteriorLight").visible=opened
		for i in range(fridge.get_node("Food").get_child_count()): fridge.get_node("Food").get_child(i).visible=i<int(c.public.flags.get("fridge_food",0))
	var radio=c.map.get_node_or_null("BathroomRelay/BatteryRadio")
	if radio:
		var location=radio_location(c.public); radio.visible=location!="packed"
		var at=Vector3(-6.6,.745,4.6) if location=="living" else Vector3(2.4,1.12,-4.75)
		if radio.position!=at: radio.position=at
		var area=c.targets.get("portable_radio")
		if area: area.collision_layer=4 if location=="living" else 0
	var block=c.map.get_node_or_null("ResidentialShells/BlockB")
	if block:
		for n in block.get_children():
			if n is Light3D: n.visible=not c.public.flags.get("block_b_off",false)
