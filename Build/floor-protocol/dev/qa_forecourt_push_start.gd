extends "./qa_forecourt.gd"
## Same genuine D2-03 post-laundry save, registration and E-only push.
## End at the white box, before visiting 03. No player camera changes.
var caster_view: SubViewport
var caster_eye: Camera3D
var exposures={}
var tread=PackedVector3Array()
var rolled=false

func observe_casters(tag: String):
	var fuel=c.five_day.fuel
	var stage=fuel.stage
	var mark=stage.caster_shade
	var feet=mark.get_active_material(0).get_shader_parameter("feet")
	var space=p.get_world_3d().direct_space_state
	var travel=fuel.CART_START.z-fuel.cart.position.z
	var gaps=[]
	var aligned=true
	var nominal=mark.to_global(Vector3.ZERO).y
	for axle in stage.bogie.axles:
		# The tread actually rotates. A rotated AABB corner is not a toe.
		var wheel=axle.tyre
		var hub=wheel.global_position
		var y=wheel.global_basis.transposed()*Vector3.UP
		var low=INF
		for point in tread: low=minf(low,y.dot(point))
		var ray=PhysicsRayQueryParameters3D.create(hub+Vector3.UP*.06,hub-Vector3.UP*.15,1,[fuel.cart.get_rid(),p.get_rid()])
		var hit=space.intersect_ray(ray)
		var gap=hub.y+low-hit.position.y if not hit.is_empty() else INF
		gaps.append(snappedf(gap*1000.,.001))
		var at=mark.to_local(hub)
		var centre=Vector2(signf(at.x)*feet.x,feet.z if at.z>0. else feet.y)
		var ok=absf(gap)<.002 and absf(nominal-hit.position.y)<.002 and centre.distance_to(Vector2(at.x,at.z))<.01
		if not ok: print("CASTER_MISS ",tag," hub=",hub-c.ORIGIN," hit=",hit)
		aligned=aligned and ok
	print("CASTER_GRADE ",tag," travel=",travel," chassis_y=",fuel.cart.position.y," film_base=",nominal," mm=",gaps)
	check(aligned and gaps.size()==4,tag+" rotating tyres and caster shade on the slab within 2 mm")
	if tag=="start":
		check(travel<.35 and stage.bogie.traveled>.001 and fuel.cart.position.y<fuel.CART_START.y-.005,
			"first loaded roll after the ten millimetre chassis settlement")
	caster_eye.global_position=mark.to_global(Vector3(1.31,.26,.61))
	caster_eye.look_at(mark.to_global(Vector3(0,.186,0)))
	caster_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	exposures[tag]=caster_view.get_texture().get_image()

func first_motion():
	if rolled: return
	var fuel=c.five_day.fuel
	if fuel.CART_START.z-fuel.cart.position.z<.001: return
	rolled=true
	observe_casters("start")

func route():
	if not check(current_endpoint()=="D2-03" and c.public.five_day.done.is_empty(),"actual post-laundry route save"): return
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not check(qa_timing=="realtime" and DisplayServer.get_name()!="headless" and not path.is_empty(),"scheduled live push and capture path"): return
	if not await drink_water(): return
	if not await physical("register"): return
	var stage=c.five_day.fuel.stage
	if not check(stage.bogie.axles.size()==4,"real four caster deck"): return
	var mesh=stage.bogie.axles[0].tyre.mesh
	for i in mesh.get_surface_count(): tread.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	caster_view=SubViewport.new()
	caster_view.world_3d=p.get_world_3d()
	caster_view.size=Vector2i(960,540)
	caster_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(caster_view)
	caster_eye=Camera3D.new()
	caster_eye.cull_mask=1
	caster_eye.fov=39.
	caster_view.add_child(caster_eye)
	await observe_casters("rest")
	process_frame.connect(watch)
	RenderingServer.frame_pre_draw.connect(first_motion)
	var docked=await physical("cart")
	RenderingServer.frame_pre_draw.disconnect(first_motion)
	process_frame.disconnect(watch)
	if docked:
		check(sounds.has("rollers"),"castors heard during the loaded push")
		await observe_casters("dock")
		await step(58)
		check(stage.life.milk.alarm>.98 and not c.public.five_day.done.has("empty"),"the real call interrupts the dairy count before 03")
		check(rolled and shots.has("wheels") and wheel_side!=null and not wheel_side.is_empty()
			and wheel_side.save_webp(path.get_basename()+"-wheels-side-detail.webp",true,.92)==OK,"original rolling hand exposure")
		for tag in ["rest","start","dock"]:
			check(exposures.has(tag) and not exposures[tag].is_empty()
				and exposures[tag].save_webp(path.get_basename()+"-caster-"+tag+".webp",true,.93)==OK,tag+" caster exposure")
	caster_view.queue_free()
