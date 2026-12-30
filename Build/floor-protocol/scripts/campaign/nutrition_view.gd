extends RefCounted
const Spring=preload("res://scripts/campaign/spring_bottle.gd")
const Food=preload("res://scripts/campaign/food_catalog.gd")
var prototypes={}
var props={}
var effects={}
var item_hands={}
var springs={}
func bind_water(c):
	springs.clear()
	for key in c.targets:
		if not str(key).begins_with("water_"): continue
		var machine=c.targets[key].get_parent().get_node_or_null("SpringWorks")
		if is_instance_valid(machine) and machine.key==key:
			springs[key]=machine
			machine.show_level(int(c.Nutrition.source(c.public,key).remaining),0.,0.)

func water_levels(c,delta: float):
	for key in springs:
		var machine=springs[key]
		if not is_instance_valid(machine): continue
		var pouring=false
		for fx in effects.values():
			if fx.station==key and fx.time>0. and fx.time<.35:
				pouring=true
				break
		machine.show_level(int(c.Nutrition.source(c.public,key).remaining),1. if pouring else 0.,delta)

func clear_hands(id: int):
	var hands=item_hands.get(id)
	if is_instance_valid(hands): hands.queue_free()
	item_hands.erase(id)
func reset():
	springs.clear()
	for id in item_hands.keys(): clear_hands(id)
	for p in props.values():
		if is_instance_valid(p): p.queue_free()
	for p in prototypes.values():
		if is_instance_valid(p): p.free()
	props.clear(); prototypes.clear(); effects.clear()
func prepare(c):
	if not prototypes.is_empty(): return
	var library=preload("res://scripts/asset_library.gd").new()
	for key in ["bottle","aid","battery"]:
		var node=Node3D.new(); c.add_child(node); node.hide(); node.process_mode=Node.PROCESS_MODE_DISABLED
		var model=Spring.make(true) if key=="bottle" else preload("res://scripts/campaign/field_clinic.gd").bandage() if key=="aid" else preload("res://scripts/campaign/nickel_cell.gd").cell(); node.add_child(model)
		var bounds=library.bounds(model); var factor=(.23 if key=="bottle" else .10)/maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
		model.scale=Vector3.ONE*factor; model.position=-bounds.get_center()*factor
		if key=="bottle":
			var stream=MeshInstance3D.new(); stream.name="WaterStream"; var mesh=CylinderMesh.new(); mesh.top_radius=.0051; mesh.bottom_radius=.0041; mesh.height=.067; stream.mesh=mesh
			var material=StandardMaterial3D.new(); material.albedo_color=Color(.58,.83,.94,.67); material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; stream.material_override=material; stream.hide(); node.add_child(stream)
		prototypes[key]=node
	for key in Food.ITEMS:
		if key in Food.CANS:
			var can=preload("res://scripts/campaign/drink_can.gd").make(key,true)
			c.add_child(can); can.hide(); can.process_mode=Node.PROCESS_MODE_DISABLED; prototypes[key]=can
			continue
		if key=="water":
			var bottle=preload("res://scripts/held_prop_factory.gd").create("water",library)
			preload("res://scripts/campaign/counter_meals.gd").open_bottle(bottle,true)
			c.add_child(bottle); bottle.hide(); bottle.process_mode=Node.PROCESS_MODE_DISABLED; prototypes.water=bottle
			continue
		var node=Node3D.new(); c.add_child(node); node.hide(); node.process_mode=Node.PROCESS_MODE_DISABLED
		node.add_child(preload("res://scripts/held_prop_factory.gd").create(key,library))
		prototypes[key]=node
func play(c,id: int,item: String,station: String="",mode: String="drink"):
	prepare(c)
	var player=c.game.players.get(id)
	if not player: return
	clear_hands(id)
	if props.has(id) and is_instance_valid(props[id]): props[id].queue_free()
	var key="bottle" if item=="water" else item if Food.DEFINITIONS.has(item) else "battery" if item=="battery" else "aid"
	var drinking=item in Food.DRINKS and station.is_empty() and mode=="drink"
	if drinking: key=item
	var prop
	if item=="apple":
		var index=c.Fruit.TARGETS.find(station)
		if index<0: return
		prop=Node3D.new()
		var fruit=MeshInstance3D.new(); fruit.mesh=c.Fruit.specimen(index); prop.add_child(fruit)
	else: prop=prototypes[key].duplicate()
	prop.name="ConsumedItem"; c.add_child(prop); props[id]=prop
	if player.local and station.is_empty() and item in Food.ITEMS and item!="pizza":
		# Same mask as the local body: other cameras see the world action,
		# the owner sees exactly one close-up through the equipment lens.
		for mesh in prop.find_children("*","GeometryInstance3D",true,false):
			preload("res://scripts/render_layers.gd").set_mask(mesh,4)
	prop.hide() # Wait until the previous held item has been lowered.
	var from=player.global_position+Vector3(0,1.05,-.3).rotated(Vector3.UP,player.yaw if player.local else player.target_yaw)
	if c.targets.has(station):
		var target=c.targets[station]
		from=(target.get_parent().to_global(target.get_meta("spout")) if target.has_meta("spout") else target.global_position)+Vector3.DOWN*(.052 if item=="apple" else .18)
	effects[id]={"time":0.0,"age":0.0,"item":item,"source":from,"station":station,"mode":mode}
	if item not in ["pizza","apple"]: player.avatar.play_action("aid",1.9)
	prop.global_position=from
	if (item in ["pizza","apple"] or drinking or item in preload("res://scripts/campaign/counter_meals.gd").MENU) and is_instance_valid(player.equipment) and is_instance_valid(player.equipment.rig) and player.equipment.chains.has("right") and player.equipment.palms.has("right"):
		var hands=preload("res://scripts/campaign/nutrition_drink_hand.gd").new() if drinking else preload("res://scripts/campaign/nutrition_pizza_hands.gd").new()
		player.equipment.rig.add_child(hands); hands.configure(self,c,player,prop); item_hands[id]=hands
func tick(c,delta: float):
	if not springs.is_empty(): water_levels(c,delta)
	for id in effects.keys():
		var fx=effects[id]; var prop=props.get(id); var player=c.game.players.get(id)
		fx.age=float(fx.get("age",0))+delta
		var cancelled=not is_instance_valid(player) or not is_instance_valid(prop) or fx.age>3
		if not cancelled: cancelled=player.downed or player.hidden or player.captured or player.inventory.bag_open or player.death_until>c.game.state.get("elapsed",0)
		if cancelled:
			if is_instance_valid(prop): prop.queue_free()
			clear_hands(id); props.erase(id); effects.erase(id); continue
		if player and is_instance_valid(prop) and not player.held_item.shows("nutrition"):
			prop.hide(); continue
		if is_instance_valid(prop):
			prop.show()
			if fx.item=="pizza" and not fx.get("cue_attempted",false):
				fx["cue_attempted"]=true; preload("res://scripts/world_interaction_audio.gd").play(c,prop,"cargo_pickup")
		fx.time+=delta
		if fx.item=="apple" and fx.time>=.92 and not fx.get("tasted",false):
			fx["tasted"]=true
			prop.get_child(0).mesh=c.Fruit.specimen(c.Fruit.TARGETS.find(fx.station),true)
			c.Fruit.crunch(c,player)
		if fx.item in preload("res://scripts/campaign/counter_meals.gd").EDIBLES and fx.time>=.92 and not fx.get("tasted",false):
			fx["tasted"]=true
			preload("res://scripts/campaign/counter_meals.gd").tasted(prop,fx.item,true)
		if fx.item=="water":
			if fx.station.is_empty() and fx.mode=="drink":
				Spring.level(prop,Spring.after_sip(float(fx.time)))
			else:
				# Water from the tap enters the prop while the stream is visible.
				var bottle=prop.get_child(0)
				var fill=smoothstep(.0,.34,float(fx.time))
				Spring.level(bottle,fill if fx.mode=="fill" else minf(fill,Spring.after_sip(float(fx.time))))
		if not is_instance_valid(prop) or not player or fx.time>=1.5:
			if is_instance_valid(prop): prop.queue_free()
			clear_hands(id); props.erase(id); effects.erase(id); continue
		if is_instance_valid(item_hands.get(id)):
			if item_hands[id].usable(): continue
			clear_hands(id)
		var yaw=player.yaw if player.local else player.target_yaw
		var hand=player.global_position+Vector3(.2,1.1,-.35).rotated(Vector3.UP,yaw)
		var mouth=player.global_position+Vector3(.08,1.47 if fx.item=="apple" or Food.DEFINITIONS.has(fx.item) else 1.15,-.19).rotated(Vector3.UP,yaw)
		var t=float(fx.time)
		if t<.35 and not fx.station.is_empty(): prop.global_position=fx.source
		elif t<.7: prop.global_position=fx.source.lerp(hand,smoothstep(.35 if not fx.station.is_empty() else 0,.7,t))
		elif t<1.15: prop.global_position=hand.lerp(mouth if fx.mode!="fill" else hand,smoothstep(.7,.95,t))
		else: prop.global_position=(mouth if fx.mode!="fill" else hand).lerp(hand+Vector3.DOWN*.4,smoothstep(1.15,1.5,t))
		prop.rotation=Vector3(-.6 if fx.item in Food.DRINKS and fx.mode!="fill" and t>.9 and t<1.15 else 0,yaw,0)
		var stream=prop.get_node_or_null("WaterStream")
		if stream:
			stream.visible=t<.35 and not fx.station.is_empty(); stream.global_position=fx.source+Vector3.UP*.148
