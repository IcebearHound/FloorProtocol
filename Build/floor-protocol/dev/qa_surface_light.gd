extends "./qa_district_light.gd"
## Native preview regression: same person, moving parcel, blackout, power
## restoration and flashlight. Includes all original room and street checks.
const Carton=preload("res://scripts/campaign/post_carton.gd")
const Items=preload("res://scripts/campaign/physical_items.gd")
const GARAGE_LEVEL=preload("res://scripts/campaign/garden_plan.gd").LEVEL
const EYE=Vector3(-5.,GARAGE_LEVEL+1.64,1.)
const SUBJECT=Vector3(-5.,GARAGE_LEVEL+.003,3.21)
const AIM=SUBJECT+Vector3(-.11,1.08,-.10)

func rendering_checks(lighting):
	await super.rendering_checks(lighting)
	var home=c.map.get_node("Buildings/HouseA")
	var saved=c.model.data.duplicate(true)
	var previous=[p.global_transform,p.target_pos,p.camera.transform,p.camera.fov,p.inventory.equipped,p.flashlight,game.neighborhood_shadows]
	game.set_neighborhood_shadows(2)
	visit("D1-01")
	var mobile=lighting.receivers
	var sun=c.map.get_node("Sun")
	var native=c.environment
	check(native.ambient_light_source==Environment.AMBIENT_SOURCE_SKY and native.reflected_light_source==Environment.REFLECTION_SOURCE_SKY,"diffuse and reflective materials see the district sky")
	var jug=home.get_node("ClearPitcher")
	check(jug.material_override is ShaderMaterial and jug.material_override.shader==preload("res://shaders/vessel_glass.gdshader") and not c.map.get_node("Buildings/A02/Blender_Vaso").visible and home.get_node("Preparation").mesh.surface_get_material(0) is StandardMaterial3D,"only the replacement glass pitcher is transparent, original hidden and fittings opaque")
	check(mobile.sheltered(home.to_global(Vector3(2.,1.,6.3))) and not mobile.sheltered(home.to_global(Vector3(-1.5,1.,5.6))),"the projecting bay stays indoors, the doorstep does not")
	check(mobile.sheltered(home.to_global(SUBJECT)) and not mobile.sheltered(home.to_global(SUBJECT+Vector3.BACK*2.2)),"the sun stops at the roller even below the house floor level")
	check(lighting.memory.get_node("GarageFinish").layers==lighting.LAYER,"the indoor finish does not receive the shadowless street sun")
	var thermal=c.handbook.phone.camera_app.thermal_scene
	thermal.register(mobile)
	check(not thermal.entries.has(mobile.get_instance_id()) and mobile.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one optical contact batch, never a thermal obstacle or extra caster")
	var visitor=c.five_day.Actor.new()
	c.five_day.root.add_child(visitor)
	visitor.build(c.RESIDENT_SKINS[3])
	var parcel=Carton.aunt()
	c.five_day.root.add_child(parcel)
	var coat=visitor.avatar.model.find_children("*","MeshInstance3D",true,false)[0]
	var box=parcel.get_node("SealedCarton")
	visitor.hide(); parcel.hide(); mobile.sync()
	var before_contacts=mobile.shapes.slice(0,mobile.used)
	visitor.global_position=home.to_global(Vector3(1.48,.49,1.9))
	parcel.global_position=visitor.global_position+Vector3(.67,.145,.2)
	p.global_position=home.to_global(EYE)-Vector3.UP*1.5
	p.target_pos=p.position
	visitor.show(); parcel.show(); mobile.sync()
	check(not sun.shadow_enabled and not (sun.light_cull_mask & 4) and coat.layers==lighting.LAYER and box.layers==lighting.LAYER,"no shadowless sun on the indoor player, visitor or parcel")
	# The moving character now casts one body contact and a smaller one
	# per sole. Count the active shapes, not unused capacity in the batch.
	var contacts=mobile.shapes.slice(0,mobile.used)
	check(contacts.count(mobile.BODY)==before_contacts.count(mobile.BODY)+1 and contacts.count(mobile.SOLE)==before_contacts.count(mobile.SOLE)+2,"the visitor casts a body contact and two distinct sole contacts")
	check(contacts.count(mobile.PARCEL)==before_contacts.count(mobile.PARCEL)+1 and mobile.used==before_contacts.size()+4,"the carton retains its own ground contact")
	var tag=MeshInstance3D.new()
	tag.mesh=BoxMesh.new(); tag.hide(); parcel.add_child(tag)
	await process_frame
	check(tag.layers==lighting.LAYER,"attachments added after entry inherit the indoor receiver")
	visitor.global_position=c.ORIGIN+STREET_EYE
	parcel.global_position=visitor.global_position+Vector3.RIGHT
	p.global_position=visitor.global_position+Vector3.LEFT
	mobile.sync()
	check(sun.light_cull_mask & 4 and coat.layers==1 and box.layers==1 and tag.layers==1,"returning to the street restores direct light on all receivers")
	tag.free()
	game.set_neighborhood_shadows(previous[6])
	visit("D5-06")
	c.model.data.supplies.flashlight=1
	Items.reconcile(c,p.peer_id)
	c.public=c.model.public_view()
	c.public.flags.home_lights={"home_light_garage":true}
	c.public.power=0
	lighting.tick()
	visitor.global_position=home.to_global(SUBJECT); visitor.rotation.y=PI
	parcel.global_position=visitor.global_position+Vector3(-.56,.145,-.18)
	p.global_position=home.to_global(EYE)-Vector3.UP*1.5
	p.target_pos=p.position
	p.camera.global_position=home.to_global(EYE)
	p.camera.look_at(home.to_global(AIM)); p.camera.current=true; p.camera.fov=68.
	p.inventory.bag_open=false; p.inventory.action_until=0; p.inventory.equipped="flashlight"
	p.flashlight=false
	settle_hands()
	var hands=p.arm_motion.lighting
	var unlit=hands.fill.light_energy
	var bounce=lighting.fixtures.home_light_garage.bounce
	check(not bounce.visible and bounce.light_energy==0. and not bounce.shadow_enabled,"outage leaves no residual ceiling return")
	check(hands.active and unlit<.17 and hands.fill.light_color.b>hands.fill.light_color.r,"unlit equipment takes only a dim cool fill")
	var samples={}
	var targets={"face":visitor.global_position+Vector3.UP*1.67,"shirt":visitor.global_position+Vector3.UP*1.25,"parcel":box.to_global(box.get_aabb().get_center())}
	samples.outage=sample_subjects(await shot("garage-outage",EYE,AIM),targets)
	# Crossing the sill updates receivers on frame_pre_draw, not on a
	# hand pose update. Headless runs don't draw a frame here.
	if DisplayServer.get_name()=="headless": mobile.sync()
	check(coat.layers==lighting.LAYER and box.layers==lighting.LAYER,"the man and carton stay sheltered on the lower garage slab")
	var palm=held_luma()
	p.flashlight=true; settle_hands()
	check(p.lamp.visible and hands.rim.light_color.r>hands.rim.light_color.b,"the active beam warms the leading edge of the held model")
	check((p.lamp.light_projector!=null)==(RenderingServer.get_current_rendering_method()=="forward_plus"),"beam roll-off uses a projector only on Forward+")
	samples.beam=sample_subjects(await shot("garage-beam",EYE,AIM),targets)
	var lit_palm=held_luma()
	p.flashlight=false; c.public.power=120; lighting.tick(); settle_hands()
	check(bounce.visible and bounce.light_energy>0 and not bounce.shadow_enabled,"restored power brings back the same ceiling return without a shadow slot")
	check(hands.fill.light_energy>unlit*1.5 and hands.fill.light_color.r>hands.fill.light_color.b,"the room switch also reaches the separate equipment viewport")
	var fixture=lighting.fixtures.home_light_garage
	var levels=[fixture.light.light_energy,bounce.light_energy,lighting.memory.garage.light_energy]
	c.district_view.update(c); c.neighborhood_environment.update(c); lighting.tick()
	check(levels==[fixture.light.light_energy,bounce.light_energy,lighting.memory.garage.light_energy],"refreshing the district cannot dim the room circuit or overwrite the shutter spill")
	samples.mains=sample_subjects(await shot("garage-mains",EYE,AIM),targets)
	if not shots.is_empty():
		var dark=shots["garage-outage"]
		rendering.garage=samples
		for zone in targets:
			check(samples.beam[zone]>samples.outage[zone]*1.35 and samples.mains[zone]>samples.outage[zone]*1.25,"the beam and ceiling light each reveal the "+zone)
		check(absf(samples.beam.shelf-samples.outage.shelf)<.015,"the shelf outside the cone stays in shadow")
		check(dark>.03 and dark<.14,"blackout keeps structure without lifting deep night into daylight")
		check(shots["garage-beam"]>dark*1.8 and shots["garage-mains"]>dark*1.5,"torch and room light each recover the subject from the blackout")
		check(palm>0. and lit_palm>palm*1.15,"visible equipment responds to the beam, not just the world camera")
		rendering.held_luminance=[palm,lit_palm,held_luma()]
	visitor.free(); parcel.free()
	var roller=preload("res://scripts/campaign/garage_shutter.gd")
	var gate=lighting.memory.shutter
	var before=lighting.memory.garage.light_energy
	roller.advance(gate,true,4.)
	lighting.tick()
	check(gate.get_meta("opening")>.99 and lighting.memory.garage.light_energy>before,"raising the physical roller admits more exterior light")
	roller.advance(gate,false,4.)
	lighting.tick()
	check(is_equal_approx(lighting.memory.garage.light_energy,before),"the shutter closes back down to the same edge light")
	c.model.data=saved; c.public=c.model.public_view(); c.update_stage()
	p.global_transform=previous[0]; p.target_pos=previous[1]
	p.camera.transform=previous[2]; p.camera.fov=previous[3]
	p.inventory.equipped=previous[4]; p.flashlight=previous[5]
	settle_hands()

# Sample the rendered subject, not just the wall behind it. The shelf at
# frame left is outside the cone and guards against a global exposure lift.
func sample_subjects(img: Image,targets: Dictionary) -> Dictionary:
	if not img: return {}
	var zones={"shelf":Vector2(.077,.45)}
	for key in targets: zones[key]=p.camera.unproject_position(targets[key])/view.get_visible_rect().size
	var sampled={}
	for key in zones:
		var centre=Vector2i(zones[key]*Vector2(img.get_size()))
		var total=0.
		for y in range(centre.y-12,centre.y+12):
			for x in range(centre.x-12,centre.x+12):
				total+=img.get_pixel(x,y).get_luminance()
		sampled[key]=total/(24.*24.)
	return sampled

func held_luma() -> float:
	if DisplayServer.get_name()=="headless": return 0.
	var img=p.arm_motion.viewport.get_texture().get_image()
	var total=0.; var count=0
	for y in range(img.get_height()/2,img.get_height(),5):
		for x in range(img.get_width()/2,img.get_width(),5):
			var color=img.get_pixel(x,y)
			if color.a<.9: continue
			total+=color.get_luminance(); count+=1
	return total/maxi(1,count)
