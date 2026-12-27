extends SceneTree
## Real till fittings, factory meshes, translated lot, pickup key and order.
const Items=preload("res://scripts/campaign/physical_items.gd")
const Tray=preload("res://scripts/campaign/till_handoff.gd")
const Fittings=preload("res://scripts/campaign/street_fittings.gd")
const SHIFT=Vector3(12,0,-4)
var checks=0
var failures=0

class Fixture:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var root=Node3D.new()
	var c={"map":root,"public":{"supplies":{},"total_time":6.,"five_day":{"event":"D1-05","world":{"actors":{}},"done":{},"failed":false,"branches":{}}}}
	var physical_sources={}
	func station_target(id): return root if id=="shop" else null
var w=Fixture.new()

func check(ok: bool,note: String):
	checks+=1
	if not ok:
		failures+=1; push_error(note)
func _initialize(): call_deferred("run")

func hit(node,offset: Vector3) -> bool:
	var at=node.global_position+offset
	var q=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.42,at-Vector3.UP*.06,5)
	q.collide_with_areas=true
	return w.root.get_world_3d().direct_space_state.intersect_ray(q).get("collider")==node

func frame(name: String,node):
	if DisplayServer.get_name()=="headless": return
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): return
	var eye=root.get_camera_3d()
	var at=node.global_position
	eye.global_position=at+Vector3(.74,.61,.035)
	eye.look_at(at)
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(out.path_join(name+".webp"),true,.92)==OK,"save "+name)

# Isolate the emergency lamp at the original D1-05 standing height.
func aisle(paper: Node3D):
	var lamp=preload("res://scripts/campaign/display_stock.gd").generator(w.root,w.c)
	check(not lamp.visible and lamp.position.is_equal_approx(Vector3(4.2,2.65,-76)+SHIFT),"generator follows the itinerary lot")
	check(is_equal_approx(lamp.light_energy,2.4) and is_equal_approx(lamp.omni_range,7.),"same diffuse pool reaches the door")
	if DisplayServer.get_name()=="headless": return
	lamp.show()
	var eye=root.get_camera_3d()
	eye.fov=70
	eye.global_position=w.root.to_global(Vector3(5.565,2.321,-78.17)+SHIFT)
	eye.look_at(paper.global_position)
	var coated=lamp.light_specular
	var pixels=[]
	for strength in [1.,coated]:
		lamp.light_specular=strength
		for tick in 3: await process_frame
		await RenderingServer.frame_post_draw
		var shot=root.get_texture().get_image()
		var size=shot.get_size()
		var plate=Rect2i(Vector2i(size.x*.27,size.y*.54),Vector2i(size.x*.34,size.y*.46))
		plate=plate.intersection(Rect2i(Vector2i.ZERO,size))
		var blown=0
		for y in range(plate.position.y,plate.end.y,2):
			for x in range(plate.position.x,plate.end.x,2):
				var color=shot.get_pixel(x,y)
				if color.r>.96 and color.g>.87: blown+=1
		pixels.append(blown)
		var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		if not out.is_empty():
			var tag="bare" if strength==1. else "aisle"
			check(shot.save_webp(out.path_join(tag+".webp"),false,.97)==OK,tag)
	print("AISLE saturated quarter samples ",pixels)
	lamp.hide()
	eye.fov=39.

func contact(article,paper: bool):
	var low=Vector2(INF,INF)
	var deck=article.get_parent().global_position.y
	for bit in article.find_children("*","MeshInstance3D",true,false):
		if not bit.visible or not bit.mesh: continue
		for vertex in bit.mesh.get_faces():
			var pt=bit.global_transform*vertex
			var half=0 if article.to_local(pt).z<0. else 1
			low[half]=minf(low[half],pt.y-deck)
	print("COUNTER_CONTACT ",article.name," mm ",low*1000)
	check(absf(low[0])<.0007 and (paper or absf(low[1])<.0007),"rests on surface, both ends of lamp touch")
	if paper:
		var side=article.get_node("PrintedFace").global_basis.z
		check(side.dot(Vector3.UP)>.999 and (-article.global_basis.y).dot(Vector3.RIGHT)>.96,"map upright facing the customer")
	else:
		check(article.get_node("Slider").global_position.y>deck+.04,"switch faces up with barrel supported")

func run():
	var eye=Camera3D.new(); eye.fov=39.; root.add_child(eye)
	var env=Environment.new(); eye.environment=env
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b1c6dc"); env.ambient_light_energy=.49
	var room=Node3D.new(); room.name="Buildings"; w.root.add_child(room)
	var shop=preload("res://huaiyin_v6/map/prefabs/store.tscn").instantiate()
	shop.name="B05"; room.add_child(shop); shop.position=Vector3(8.973209,0,-78.217834)+SHIFT
	w.root.position=Vector3(3000,0,-800)
	w.root.set_meta("layout_revision",Tray.Space.REVISION); w.root.set_meta("v8_offsets",{"B05":SHIFT})
	root.add_child(w.root)
	Fittings.build(w.root,"B05","TillFittings")
	Items.sources(w)
	check(w.physical_sources.is_empty(),"nothing for sale until route marked")
	var f=w.c.public.five_day
	f.done.map=true
	Items.sources(w)
	var lamp=w.physical_sources[Tray.FIRST]
	check(lamp.visible and lamp.get_meta("campaign_target")=="shop","lamp is a direct hit on the existing checkout")
	var begin=lamp.position
	check(is_equal_approx(begin.x,Tray.DECK.x+SHIFT.x-Tray.TRAVEL),"slide begins on cashier side")
	w.c.public.total_time+=.23
	Items.sources(w)
	check(absf(lamp.position.x-begin.x-Tray.TRAVEL*.5)<.001,"slides rather than hovers")
	w.c.public.total_time+=.27
	Items.sources(w)
	check(lamp.position.distance_to(Tray.DECK+SHIFT)<.0001,"arrives beside till clear of press")
	await physics_frame; await physics_frame
	check(hit(lamp,Vector3.ZERO),"shop ray intersects the lamp")
	contact(lamp.article,false)
	await frame("torch",lamp)
	f.done.flashlight=true; f.done.refuse=true
	f.world.actors.shop_customer={"phase":"window_shift"}
	Items.sources(w)
	check(not lamp.visible and not lamp.collision_layer and w.physical_sources.size()==1,"wait for the departing customer; no residual lamp hit")
	f.world.actors.shop_customer.phase="departed"
	Items.sources(w); w.c.public.total_time+=.81; Items.sources(w)
	var paper=w.physical_sources[Tray.LAST]
	check(paper.visible and paper.position.distance_to(lamp.position)<.0002,"the map takes the same counter spot")
	await physics_frame; await physics_frame
	check(hit(paper,Vector3(.1,0,.04)),"directly looking at the map still picks the shop")
	contact(paper.article,true)
	await frame("map",paper)
	await aisle(paper)
	f.done.paper_map=true
	Items.sources(w)
	check(not paper.visible and not paper.collision_layer,"map and its target leave together")
	f.event="D2-01"; f.order={"glass":true}; f.done={"real_label":true}
	Items.sources(w)
	check(w.physical_sources.size()==2 and Items.grants(w.c.public,"D2-01/receive").replacement_glass==1,"paid glass stays inside its original sealed carton")
	f.event="D3-05"; f.done={}
	Items.sources(w)
	check(w.physical_sources.size()==2 and Items.grants(w.c.public,"D3-05/materials").repair_stock==4,"no fifth bracket suspended above the four-door case")
	f.event="D1-05"; f.done={"refuse":true}
	Items.sources(w)
	check(paper.visible and w.physical_sources.size()==2,"restored handoff reuses the same source")
	w.root.free(); eye.free()
	print("HANDOFF ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
