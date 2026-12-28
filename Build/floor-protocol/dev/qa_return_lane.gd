extends "res://dev/qa_field_instruments.gd"
## The public snapshot, not the order of any individual player's visits,
## controls this room. Exercise live days and the rewind/new-save path.
const Campaign=preload("res://scripts/campaign/five_day_rules.gd")
var home: Node3D
var room

func spot(label: String,body: Vector3,target: Vector3):
	if DisplayServer.get_name()=="headless": return
	p.global_position=home.to_global(body)
	p.velocity=Vector3.ZERO
	await create_timer(.25).timeout
	var d=home.to_global(target)-p.camera.global_position
	p.yaw=atan2(-d.x,-d.z)
	p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	await create_timer(.29).timeout
	await capture(label)

func arrive(id: String,index: int):
	c.model.data.five_day.history=Campaign.catalog().keys().slice(0,Campaign.catalog().keys().find(id))
	Campaign.enter(c.model,id)
	c.five_day.initialize_event()
	c.five_day.commit()
	await create_timer(.57).timeout
	check(room.stage==index and room.block.get_shader_parameter("walker").is_equal_approx(room.WALKS[index]),"registered sheet "+id)
	check(room.umbrella.visible==(index==5),"only one red umbrella in the house "+id)

func drill():
	await create_timer(.57).timeout
	c.campaign_inventory.equip("none")
	home=c.map.get_node("Buildings/HouseA")
	room=home.get_node_or_null("FerryLane")
	if not check(is_instance_valid(room) and c.home_lighting.memory.street==room,"interior belongs to the active house"): return
	check(room.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra hits on latches, boards or switches")
	check(room.stage==0 and not room.umbrella.visible,"the bridge starts empty")
	var entry=home.to_local(c.Layout.home_point(c,"EntryInside","HouseA"))
	var lounge=Vector3(2.,.56,3.09)
	var mat=Vector3(4.045,.56,4.537)
	var living=Vector3(.94,.56,4.905)
	await spot("threshold",entry,Vector3(3.83,1.8,4.27))
	await spot("passage",lounge,Vector3(.5,1.71,5.82))
	await spot("gallery",Vector3(.032,.56,4.585),Vector3(.137,1.91,3.021))
	await spot("morning",mat,room.FRAME)
	c.model.data.flags.home_lights={"home_light_living":true}
	c.public=c.model.public_view()
	c.home_lighting.tick()
	check(room.block.get_shader_parameter("pool")>0. and room.bulb.emission_energy_multiplier>1.,"the brass shade shares the living circuit")
	await spot("lit",mat,room.FRAME)
	await arrive("D1-05",1)
	var circuit=c.home_lighting.fixtures.home_light_living
	check(room.bulb.emission_energy_multiplier==0. and circuit.latched and not circuit.on and not circuit.light.visible,"the blackout reaches the picture lamp without resetting the switch")
	await spot("bridge",mat,room.FRAME)
	await arrive("D2-01",2)
	check(circuit.on and circuit.latched and room.bulb.emission_energy_multiplier>1.,"morning restores both lights without another press")
	await spot("bank",mat,room.FRAME)
	await arrive("D3-01",3)
	await spot("quay",mat,room.FRAME)
	await arrive("D4-01",4)
	await spot("lintel",mat,room.FRAME)
	await spot("empty",living,room.HANGER-Vector3.UP*.46)
	await arrive("D5-02",5)
	await spot("return",living,room.HANGER-Vector3.UP*.46)
	await spot("inside",lounge,Vector3(.5,1.71,5.82))
	await arrive("D1-01",0)
