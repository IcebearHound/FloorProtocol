extends SceneTree
## No map, profile or sleep transition. Exercise the real packed clinic bed
## at Ward.build's scale; qa_bed_cranes covers the final room and sleep shot.
const Bed=preload("res://assets/five-day/bed.scn")
const Linen=preload("res://scripts/campaign/ward_linen.gd")
const POINTS=[Vector3(-8,0,-4.65),Vector3(-5.4,0,-4.65),Vector3(6,0,-4.65),Vector3(8.6,0,-4.65),Vector3(-8,0,-6.85),Vector3(-5.4,0,-6.85),Vector3(6,0,-6.85),Vector3(8.6,0,-6.85)]
var port=SubViewport.new()
var checks=0
var failed=0

func _initialize():
	run.call_deferred()

func check(ok: bool,message: String):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",message)

func levels(surface: Dictionary) -> Array:
	var result=[surface.index_data]
	for i in range(1,surface.lods.size(),2): result.append(surface.lods[i])
	return result

func cuts(source: ArrayMesh,frame: ArrayMesh,to_metres: Transform3D):
	var original=source.get("_surfaces")[0]
	var live=frame.get("_surfaces")[0]
	check(original.vertex_data==live.vertex_data and original.get("attribute_data")==live.get("attribute_data") and source.surface_get_material(0)==frame.surface_get_material(0),"original frame vertices, attributes and atlas")
	var before=levels(original); var after=levels(live)
	check(before.size()==5 and after.size()==5,"all five detail levels")
	var p=to_metres*source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var island=PackedByteArray(); island.resize(p.size())
	# Measure both source islands, not just their packed byte offsets.
	var bounds=[]
	for item in [[17356,17636,1],[17636,18308,2]]:
		var box=AABB(p[before[0].decode_u16(item[0]*6)],Vector3.ZERO)
		for i in range(3*item[0],3*item[1]):
			var v=before[0].decode_u16(i*2)
			island[v]=item[2]; box=box.expand(p[v])
		bounds.append(box)
	check(bounds[0].position.distance_to(Vector3(-.534091,.560126,-.557817))<.0001 and bounds[0].size.distance_to(Vector3(1.065636,.170906,1.513557))<.0001,"cut only the old cover")
	check(bounds[1].position.distance_to(Vector3(-.354102,.64617,-.95534))<.0001 and bounds[1].size.distance_to(Vector3(.667436,.119459,.366788))<.0001,"cut only the old pillow")
	for level in 5:
		var ix: PackedByteArray=before[level]
		var kept: PackedByteArray=after[level]
		var removed=0
		var valid=true
		for i in range(0,ix.size(),6):
			var id=island[ix.decode_u16(i)]
			if id!=island[ix.decode_u16(i+2)] or id!=island[ix.decode_u16(i+4)]: valid=false; break
			if id: removed+=1
			else:
				var dest=i-removed*6
				if dest>=kept.size() or kept.decode_u32(dest)!=ix.decode_u32(i) or kept.decode_u16(dest+4)!=ix.decode_u16(i+4):
					valid=false; break
		check(valid and removed==[952,576,272,108,52][level] and ix.size()-removed*6==kept.size(),"every retained triangle and no shared island vertices at LOD "+str(level))

func height(surface: TriangleMesh,x: float,z: float) -> float:
	var hit=surface.intersect_segment(Vector3(x,1.,z),Vector3(x,.61,z))
	return hit.position.y if not hit.is_empty() else 0.

func quality(node: MeshInstance3D,slot: int):
	var style=Linen.STYLE[slot]
	var xf=node.global_transform
	xf.origin=Vector3.ZERO
	var points=xf*node.mesh.get_faces()
	var area=AABB(points[0],Vector3.ZERO)
	var cloth=TriangleMesh.new()
	check(cloth.create_from_faces(points),"finished bedding geometry")
	var good=true
	for i in range(0,points.size(),3):
		var a=points[i]; var b=points[i+1];var c=points[i+2]
		area=area.expand(a).expand(b).expand(c)
		if not a.is_finite() or not b.is_finite() or not c.is_finite() or (b-a).cross(c-a).length()<1.e-7: good=false
	check(good and points.size()/3<4200 and node.mesh.get_surface_count()==1,"one bounded nondegenerate fabric surface")
	var stock=node.mesh.surface_get_material(0)
	check(stock.albedo_texture==Linen.WEAVE and stock.normal_texture==Linen.RELIEF and stock.roughness>.86,"original warp and weft, matte finish")
	check(area.position.x>-.52123 and area.end.x<.52123 and area.position.z>-.99 and area.end.z<.9523,"inside metal rails and end boards")
	check(.587-.014-area.end.x>.05 and .82-area.end.y>.04 and 1.01-area.end.y>.23,"number plate, body plane and sleeping eye clear")
	var crown=0.; var low=1.
	var centre=[-.021,.039,.043][style]
	var z=-.768+[0.,.018,.001][style]
	var cup=height(cloth,centre,z)
	for i in range(-16,17): crown=maxf(crown,height(cloth,centre+i*.016,z))
	check(cup>.725 and crown-cup>.017,"head depression between stuffed shoulders")
	var crest=0.
	for i in range(-8,9):
		for j in 24:
			var sample=height(cloth,i*.055,-.30+.05*j)
			low=minf(low,sample); crest=maxf(crest,sample)
	check(low>.689 and crest-low>.03,"continuous return and cover above the mattress")
	print("LINEN style=",style," triangles=",points.size()/3," dent_mm=",(crown-cup)*1000.," cover_mm=",[low*1000.,crest*1000.]," eye_clearance_mm=",(1.01-area.end.y)*1000.)

func frames():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or out.is_empty(): return
	var lens=Camera3D.new(); port.add_child(lens); lens.current=true
	lens.near=.04; lens.fov=66
	lens.environment=Environment.new()
	lens.environment.background_mode=Environment.BG_COLOR
	lens.environment.background_color=Color("303c38")
	lens.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color=Color("dfe7ee")
	lens.environment.ambient_light_energy=.53
	var key=DirectionalLight3D.new(); port.add_child(key)
	key.light_color=Color("fff0d6"); key.light_energy=1.26
	key.rotation_degrees=Vector3(-48,34,0)
	for frame in [["01",0,Vector3(1.23,1.69,.39),Vector3(0,.683,0)],
			["02",1,Vector3(1.23,1.69,.39),Vector3(0,.683,0)],
			["03",2,Vector3(1.23,1.69,.39),Vector3(0,.683,0)],
			["hem",0,Vector3(.36,1.08,.14),Vector3(.02,.728,-.405)],
			["pillow",0,Vector3(.43,1.08,-.39),Vector3(.03,.755,-.77)],
			["aisle",0,Vector3(.92,1.68,1.80),Vector3(1.16,.74,-1.24)]]:
		lens.position=POINTS[frame[1]]+frame[2]
		lens.look_at(POINTS[frame[1]]+frame[3])
		port.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var picture=port.get_texture().get_image()
		check(picture.save_webp(out.path_join("ward-linen-"+frame[0]+".webp"),false)==OK,"capture "+frame[0])

func run():
	port.size=Vector2i(1440,900)
	port.own_world_3d=true; port.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(port)
	var kit=Linen.new()
	var old=Bed.instantiate(); port.add_child(old); old.hide()
	old.scale=Vector3(.82,.81,.64)
	var packed=old.get_child(0).mesh
	var seen={}; var ward_frame
	var costs=[]
	for i in POINTS.size():
		var bed=Bed.instantiate()
		port.add_child(bed)
		bed.scale=old.scale; bed.position=POINTS[i]
		var base=bed.get_child(0)
		var pose=base.global_transform
		var now=Time.get_ticks_usec()
		kit.fit(bed,i)
		costs.append((Time.get_ticks_usec()-now)*.001)
		if not bed.has_node("WardLinen"):
			check(false,"expected production bed fit")
			break
		kit.fit(bed,i)
		var linen=bed.get_node("WardLinen")
		if not i:
			ward_frame=base.mesh
			cuts(packed,ward_frame,old.get_child(0).global_transform)
			cuts(packed.shadow_mesh,ward_frame.shadow_mesh,old.get_child(0).global_transform)
		check(base.mesh==ward_frame and base.global_transform==pose and bed.get_child_count()==2,"same original-bed transform, one retained frame")
		check(bed.find_children("*","CollisionObject3D",true,false).is_empty() and not linen.is_processing() and not linen.is_physics_processing(),"no added collisions or runtime motion")
		var style=Linen.STYLE[i]
		if not seen.has(style):
			seen[style]=linen.mesh
			quality(linen,i)
		else: check(seen[style]==linen.mesh,"shared trim and pillow")
	kit=null
	check(seen.size()==3 and is_instance_valid(ward_frame) and port.get_child(1).has_node("WardLinen"),"three reusable layouts outlive the fitter")
	var spare=Bed.instantiate()
	check(spare.get_child(0).mesh==packed and packed!=ward_frame and packed.surface_get_array_index_len(0)==55464 and packed.shadow_mesh.surface_get_array_index_len(0)==55464,"new clinic instances retain the original pair")
	spare.free()
	print("WARD build_ms=",costs)
	if not failed: await frames()
	port.free()
	await process_frame
	print("WARD_LINEN ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
