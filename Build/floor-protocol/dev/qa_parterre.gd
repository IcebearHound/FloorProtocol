extends "res://dev/qa_sedge.gd"
## Look straight down the flower bed and across it; never rotate a
## billboard toward either lens. Measure only visible submissions.
const CUTS=[
	["snapdragons",Vector3(8.827,1.48,-22.12),Vector3(9.31,.713,-24.66)],
	["freesia",Vector3(-33.06,1.124,43.913),Vector3(-32.942,.752,43.406)],
	["roses",Vector3(-.68,1.238,-25.55),Vector3(-.809,.859,-26.064)],
	["carnation",Vector3(1.021,1.018,-5.592),Vector3(1.255,.771,-5.972)],
	["dahlia",Vector3(-10.957,1.508,17.743),Vector3(-10.826,.96,17.19)],
	["stock",Vector3(6.455,1.161,-34.15),Vector3(6.538,.857,-34.973)],
	["feverfew",Vector3(-21.616,1.184,-20.803),Vector3(-21.884,.529,-21.629)],
	["lace",Vector3(-2.91,1.075,-17.822),Vector3(-2.803,.671,-18.581)],
	["plan",Vector3(9.34,3.75,-24.859),Vector3(9.32,.54,-24.68)],
	["bank",Vector3(-8.326,1.79,-17.3),Vector3(-2.58,.713,-19.838)]
]
var garden
var bed
var cut

func survey():
	var records=bed.get_meta("flowers")
	var species={}
	var tallies={}
	var ok=true
	var accounted=0
	var correct=true
	var swatches=0
	for tile in cut.get_children():
		var batch=tile.multimesh
		var key=str(tile.name).get_slice("_",0)
		var index=int(str(tile.name).get_slice("_",1))
		var row=records.filter(func(t): return t.species==key and t.patch==index)
		var stem=batch.mesh
		var mask=tile.get_node("NearShade")
		ok=ok and mask.multimesh==batch and mask.cast_shadow==3 and mask.visibility_range_end<=12.
		species[key]=stem
		tallies[key]=tallies.get(key,0)+batch.instance_count
		ok=ok and batch.instance_count==row.size() and batch.use_custom_data and tile.cast_shadow==0
		if not ok: continue
		for i in batch.instance_count:
			var item=row[i]
			var trial=batch.get_instance_transform(i)
			var target=Vector3(item.at[0],item.soil,item.at[1])
			var radius=trial.basis.x.length()*.21
			var dye=batch.get_instance_custom_data(i)
			if dye.r>0. and dye.g>0. and dye.b>0.: swatches+=1
			var a=trial.origin
			var b=a+trial.basis.y
			correct=correct and a.distance_to(target)<.0001 and absf(b.y-a.y-item.height)<.0001
			correct=correct and absf(radius-item.radius)<.0001 and batch.custom_aabb.has_point(a) and batch.custom_aabb.has_point(b)
			accounted+=1
	var expected=bed.get_meta("species_counts")
	for k in expected: ok=ok and expected[k]==tallies.get(k,0)
	check(ok and swatches==781 and correct and accounted==records.size() and species.size()==8,"all 781 stems retain location, soil depth, height, radius, cultivar, dye and culling cell")
	check(cut.get_child_count()==51 and cut.get_child_count()*3<=bed.get_child_count(),"original 154 clusters grouped by species and bed")
	var valid=true
	for family in species.values():
		var lod=family.get("_surfaces")[0].lods
		valid=valid and family.get_surface_count()==1 and lod.size()==4 and family.surface_get_array_index_len(0)<7400
	check(valid,"two native index reductions for each opaque plant")
	print("PETALS reviewed=",accounted," in ",species.size()," cultivars; variants sampled=",swatches)

func frame() -> Vector2i:
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var type=Viewport.RENDER_INFO_TYPE_VISIBLE
	return Vector2i(root.get_render_info(type,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(type,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))

func shadows() -> Vector2i:
	var mode=Viewport.RENDER_INFO_TYPE_SHADOW
	return Vector2i(root.get_render_info(mode,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(mode,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))

func rendered_stats():
	for tile in garden.get_children():
		if tile is Node3D and tile!=bed and tile!=cut: tile.hide()
	var target=Vector3(9.313,.66,-24.826)
	for d in [.76,2.3,4.5,8.0,16.,32.]:
		cam.global_position=target+Vector3(-d,.65,.39*d)
		cam.look_at(target)
		bed.hide(); cut.hide()
		var other=await frame()
		var base=shadows()
		bed.show()
		var original=await frame()-other
		bed.hide(); cut.show()
		var after=await frame()-other
		var shadow=shadows()-base
		print("PETAL_COST distance=",d," before=",original," folded=",after," casts=",shadow)
		if d==16.: check(after.x<original.x and after.y<original.y,"street lens sends fewer distant groups and triangles")

func run():
	if output.is_empty() or DisplayServer.get_name()=="headless":
		quit(2); return
	root.unfocusable=true
	var light=Environment.new()
	light.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color=Color("adc3dd")
	light.ambient_light_energy=.59
	light.background_mode=Environment.BG_COLOR
	light.background_color=Color("b3c4d1")
	cam.environment=light
	cam.fov=61.
	root.add_child(cam)
	cam.make_current()
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-47,34,0)
	sun.light_color=Color("fff3e3")
	sun.light_energy=1.54
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=40.
	root.add_child(sun)
	var source=load("res://scenes/neighborhood/courtyard_garden.scn").instantiate()
	root.add_child(source)
	garden=source.get_node("GardenLandscape")
	bed=garden.get_node("FlowerBeds")
	var previous=garden.find_children("*","CollisionObject3D",true,false)
	await capture("before",CUTS[0][1],CUTS[0][2])
	Garden.apply(garden)
	cut=garden.get_node("Flowering")
	survey()
	var fresh=Garden.flowers(garden)
	var coats=[]
	Garden.in_season(garden,coats)
	var skin=Garden.flowers(garden)
	check(skin!=fresh and coats.size()==2 and coats[1].get_shader_parameter("tilth")==cut.get_meta("tilth"),"one local weather front for petals and surveyed soil")
	check(skin==cut.get_child(0).material_override and bed.visible==false and cut.visible,"only the replacement is visible after a second pass")
	check(garden.find_children("*","CollisionObject3D",true,false)==previous,"no changes to walkable ground or trunks")
	for shot in CUTS: await capture(shot[0],shot[1],shot[2])
	for finish in coats: finish.set_shader_parameter("wetness",1.)
	await capture("rain",CUTS[2][1],CUTS[2][2])
	await rendered_stats()
	print("GARDEN PLATES ",failures," failures")
	quit(0 if not failures else 1)
