extends "res://dev/qa_parterre.gd"
## Verify a separate, close-only layer, without moving one original
## stone or adding any obstacles along the resident routes.
const LENSES=[
	["walk",Vector3(-13.38,1.28,10.2),Vector3(-11.22,.26,11.7)],
	["foot",Vector3(-12.971,.783,9.66),Vector3(-12.246,.383,9.73)],
	["west",Vector3(8.79,1.25,-22.079),Vector3(8.286,.496,-23.173)],
	["prone",Vector3(-1.795,.68,-25.71),Vector3(-1.369,.57,-23.38)],
	["shrub",Vector3(-12.85,1.18,10.39),Vector3(-11.5,.60,10.72)],
	["mow",Vector3(11.8,1.91,.398),Vector3(15.248,.499,-.262)],
	["clover",Vector3(-2.42,.946,-24.721),Vector3(-1.461,.463,-24.913)],
	["cut",Vector3(-.473,.729,-26.117),Vector3(.068,.373,-25.384)],
	["high",Vector3(-4.62,14.,-18.2),Vector3(-4.431,.68,-21.333)]
]
var floors={}
var row

func map_banks():
	for patch in garden.get_children():
		if not patch is MeshInstance3D or not str(patch.name).begins_with("PlantedTerrain_"): continue
		var f=patch.mesh.get_faces()
		for i in range(0,f.size(),3):
			var a=patch.transform*f[i]
			var b=patch.transform*f[i+1]
			var c=patch.transform*f[i+2]
			var lo=a.min(b).min(c)
			var hi=a.max(b).max(c)
			if absf((b-a).cross(c-a).y)<.000001: continue
			for x in range(floori(lo.x),floori(hi.x)+1):
				for z in range(floori(lo.z),floori(hi.z)+1):
					var k=Vector2i(x,z)
					if not floors.has(k): floors[k]=[]
					floors[k].append([a,b,c])

func on_soil(p: Vector3) -> bool:
	for tri in floors.get(Vector2i(floori(p.x),floori(p.z)),[]):
		var tri_x=tri[1]-tri[0]; var tri_y=tri[2]-tri[0]
		var rel=p-tri[0]
		var det=tri_x.cross(tri_y).y
		var u=rel.cross(tri_y).y/det
		var v=tri_x.cross(rel).y/det
		if minf(u,minf(v,1.-u-v))<-.0007: continue
		if absf(rel.y-u*tri_x.y-v*tri_y.y)<.006: return true
	return false

func audit(previous: PackedVector3Array):
	var kerb=garden.get_node("GardenConcreteEdging")
	var faces=kerb.mesh.get_faces()
	check(faces==previous and kerb.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]!=null,"every edging face retained and mapped")
	map_banks()
	var installed=0
	var over=0
	var lift=0
	var escaped=0
	var shape=row.get_child(0).multimesh.mesh
	var season=row.get_child(0).material_override
	for run in row.get_children():
		var m=run.multimesh
		if run.material_override!=season or m.mesh!=shape or run.cast_shadow or run.visibility_range_end>10.5: over+=1
		var data=m.buffer
		for i in range(0,data.size(),16):
			installed+=1
			var p=Vector3(data[i+3],data[i+7],data[i+11])
			if not m.custom_aabb.has_point(p): escaped+=1
			if not on_soil(p): lift+=1
	print("WINDROW_SURVEY feet=",installed," off=",lift," bounds=",escaped," cells=",row.get_child_count())
	check(installed>46000 and lift==0 and escaped==0,"all near blades seated on surveyed banks")
	check(over==0 and row.get_child_count()<250,"single seed mesh, single coat and no distance shadows")
	var clone=load(Garden.WINDROWS).instantiate()
	check(season!=clone.get_child(0).material_override,"weather cannot leak to the next instance")
	clone.free()

func run():
	if output.is_empty() or DisplayServer.get_name()=="headless":
		quit(2); return
	root.unfocusable=true
	var atmosphere=Environment.new()
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color=Color("acc1d4")
	atmosphere.ambient_light_energy=.61
	atmosphere.background_mode=Environment.BG_COLOR
	atmosphere.background_color=Color("b7cbda")
	cam.environment=atmosphere
	cam.fov=62.
	root.add_child(cam)
	cam.make_current()
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-44,-104,0)
	sun.light_color=Color("ffe7c6")
	sun.light_energy=1.69
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=40.
	root.add_child(sun)
	var source=load("res://scenes/neighborhood/courtyard_garden.scn").instantiate()
	root.add_child(source)
	garden=source.get_node("GardenLandscape")
	var kerb=garden.get_node("GardenConcreteEdging")
	var prior=kerb.mesh.get_faces()
	var solids=garden.find_children("*","CollisionObject3D",true,false)
	Garden.apply(garden)
	row=garden.get_node("Windrows")
	var coats=[]
	Garden.in_season(garden,coats)
	check(garden.find_children("*","CollisionObject3D",true,false)==solids,"routes and collisions undisturbed")
	audit(prior)
	for shot in LENSES: await capture(shot[0],shot[1],shot[2])
	for coat in coats: coat.set_shader_parameter("wetness",1.)
	check(kerb.material_override in coats and row.get_child(0).material_override in coats,"stone and grass both hear the rain")
	await capture("rain",LENSES[1][1],LENSES[1][2])
	var peak=Vector2i.ZERO
	for shot in LENSES:
		cam.global_position=shot[1]
		cam.look_at(shot[2],Vector3.UP)
		row.hide()
		var baseline=await frame()
		var b=shadows()
		row.show()
		var cost=await frame()-baseline
		var cast=shadows()-b
		print("BLADE ",shot[0]," ",cost," cast=",cast)
		peak=peak.max(cost)
		if shot[0]=="high": check(cost==Vector2i.ZERO,"no grass submissions 14m above a plot")
	print("EDGE_TEST ",peak," failures=",failures)
	quit(0 if failures==0 else 1)
