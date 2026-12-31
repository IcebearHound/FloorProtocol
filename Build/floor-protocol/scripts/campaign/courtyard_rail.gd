extends "res://scripts/campaign/residential_mesh.gd"
## The two lantern piers on each wall define the opening for the moving gate.
## Render one batch of each casting per wall; keep one continuous box per bay.
const PITCH=2.695675
const CREST=1.85
const PIER_CORE=.285
const ENTRANCES={"WALL_1":"G-N","WALL_2":"G-E","WALL_3":"G-S","WALL_4":"G-W"}
const STONE=5
const LAMP=6
const SLATE=Color("646960")
const LIME=Color("dbd2b9")
const IRON=Color("314c4b")
const EDGE=Color("527370")
const OLD_GOLD=Color("dba750")
const CONCRETE=preload("res://assets/forecourt/concrete.png")
const ROUGH=preload("res://assets/library/residential_surfaces/Concrete033_2K_Roughness.jpg")

static func install(map: Node3D):
	var ring=map.get_node_or_null("Ground/Compound")
	if not ring or ring.has_meta("rail_bays"): return
	var builder=new()
	builder.panel()
	var railing=builder.bake()
	builder=new()
	builder.pier()
	var post=builder.bake()
	builder=new()
	builder.medallion()
	var seal=builder.bake()
	builder=new()
	builder.lantern()
	var lamp=builder.bake()
	var n=0
	for wall in ring.get_children():
		if not str(wall.name).begins_with("WALL_"): continue
		var panels=[]; var piers=[]; var badges=[]; var lights=[]
		var bays=wall.get_children()
		for i in bays.size():
			var bay=bays[i]
			var original=bay.get_node_or_null("metalfence_both_sides_topbar")
			if not original: continue
			var body=original.get_node("AssetCollision")
			var panel_pose=bay.transform
			var length=panel_pose.basis.x.length()*PITCH
			var axis=panel_pose.basis.orthonormalized()
			var run_start=i>0 and bay.position.distance_to(bays[i-1].position)>5.
			var run_end=i+1<bays.size() and bay.position.distance_to(bays[i+1].position)>5.
			panels.append(panel_pose)
			var left=Transform3D(axis,panel_pose.origin-axis.x*length*.5)
			if i%3==0 or run_start or run_end:
				badges.append(Transform3D(axis,panel_pose.origin))
			if i%3==0 or run_start:
				piers.append(left)
			if run_start: lights.append(left)
			if run_end:
				var right=Transform3D(axis,panel_pose.origin+axis.x*length*.5)
				piers.append(right); lights.append(right)
			# Replace the old double-sided alpha sheet and its triangle mesh.
			# An upright physics basis prevents scaled collision margins at seams.
			original.hide()
			bay.basis=axis
			original.transform=Transform3D.IDENTITY
			body.transform=Transform3D.IDENTITY
			var shape=body.get_child(0)
			var block=BoxShape3D.new()
			# At the opening the stone continues past the last iron panel.
			var start_cap=PIER_CORE*.5 if run_start else 0.
			var end_cap=PIER_CORE*.5 if run_end else 0.
			block.size=Vector3(length+start_cap+end_cap,CREST,.26)
			shape.shape=block
			shape.transform=Transform3D(Basis.IDENTITY,Vector3((end_cap-start_cap)*.5,CREST*.5,0))
			body.set_meta("vault_fence",true)
			n+=1
		# Wall runs wind clockwise; the gate's local X can run either way.
		# Use the same transforms as the castings, even without a renderer.
		if lights.size()==2 and str(wall.name) in ENTRANCES:
			var gate=map.get_node_or_null("CompoundGates/"+ENTRANCES[str(wall.name)]) as Node3D
			if gate:
				var local=gate.global_transform.affine_inverse()*wall.global_transform
				var a=(local*lights[0].origin).x
				var b=(local*lights[1].origin).x
				gate.set_meta("rail_faces",Vector2(minf(a,b)+PIER_CORE*.5,maxf(a,b)-PIER_CORE*.5))
		batch(wall,"Ironwork",railing,panels)
		batch(wall,"DressedPiers",post,piers)
		batch(wall,"Sophora",seal,badges,42.)
		batch(wall,"GateLanterns",lamp,lights)
	ring.set_meta("rail_bays",n)

static func batch(parent: Node3D,title: String,mesh: Mesh,poses: Array,distance=0.):
	if poses.is_empty(): return
	var node=MultiMeshInstance3D.new()
	var group=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.mesh=mesh
	group.instance_count=poses.size()
	for i in poses.size(): group.set_instance_transform(i,poses[i])
	node.name=title; node.multimesh=group; node.visibility_range_end=distance
	parent.add_child(node)

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(PAINT if finish in [STONE,LAMP] else finish)
	if finish==STONE:
		m.albedo_texture=CONCRETE
		m.albedo_color=Color(1.63,1.55,1.49)
		m.uv1_triplanar=true
		m.uv1_world_triplanar=true
		m.uv1_scale=Vector3.ONE*.92
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness_texture=ROUGH
		m.metallic_specular=.18
		Surfaces.relief(m,Surfaces.PLASTER,.54)
	elif finish==LAMP:
		m.emission_enabled=true; m.emission=Color("ffc477"); m.emission_energy_multiplier=1.3
	elif finish==PAINT:
		m.roughness=.52; m.metallic=.24
		m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*2.6
		Surfaces.relief(m,Surfaces.PLASTER,.13)
	return m

func panel():
	var w=PITCH
	# Ashlar courses are staggered over a recessed mortar bed. The drip
	# course, foot rail and round handrail read from either side of the wall.
	box(Vector3(0,.30,0),Vector3(w,.60,.214),SLATE,STONE)
	box(Vector3(0,.143,0),Vector3(w,.166,.268),Color("727774"),STONE)
	for course in 3:
		var step=w/5
		for i in 6:
			var x=(i-.5*(course%2))*step
			var lo=maxf(0,x); var hi=minf(w,x+step)
			if hi-lo<.01: continue
			var tint=Color("a18a77").lerp(Color("84685c"),((3*i+5*course)%7)/6.)
			box(Vector3((lo+hi-w)*.5,.287+course*.114,0),Vector3(hi-lo-.011,.105,.237),tint,STONE)
	box(Vector3(0,.587,0),Vector3(w,.047,.247),SLATE,STONE)
	soft(Vector3(0,.632,0),Vector3(w-.003,.068,.308),.012,LIME,STONE,Basis.IDENTITY,.011)
	for y in [.747,1.526,1.782]:
		box(Vector3(0,y,0),Vector3(w,.048,.058),IRON)
	box(Vector3(0,1.81,0),Vector3(w,.013,.083),EDGE)
	rod(Vector3(-w*.5,1.824,0),Vector3(w*.5,1.824,0),.026,IRON,PAINT,10)
	for i in 16:
		var x=(i-7.5)*w/16.
		box(Vector3(x,1.21,0),Vector3(.026,1.106,.026),IRON)
		if i%4==0 or i%4==3:
			box(Vector3(x,.777,0),Vector3(.046,.036,.046),EDGE)
			box(Vector3(x,1.486,0),Vector3(.044,.032,.044),OLD_GOLD,METAL)
		# Insert a small diamond between paired bars below the cap.
		if i%2==0:
			for a in [-1,1]:
				for b in [-1,1]:
					box(Vector3(x+w/32.+a*.042,1.655+b*.052,0),Vector3(.018,.134,.023),EDGE,PAINT,Basis(Vector3.BACK,a*b*.68))
	for side in [-1,1]:
		var x=(w*.5-.026)*side
		box(Vector3(x,1.22,0),Vector3(.05,1.152,.087),IRON)
		for y in [.713,1.748]:
			box(Vector3(x,y,0),Vector3(.052,.043,.103),EDGE)
			rod(Vector3(x,y,-.057),Vector3(x,y,.057),.011,OLD_GOLD,METAL,6)

func pier():
	box(Vector3(0,.345,0),Vector3(.342,.69,.343),SLATE,STONE)
	box(Vector3(0,.671,0),Vector3(.371,.072,.371),LIME,STONE)
	box(Vector3(0,1.292,0),Vector3(PIER_CORE,1.21,PIER_CORE),SLATE,STONE)
	for i in 6:
		box(Vector3(0,.805+i*.19,0),Vector3(.31,.181,.306),Color("c6b59e") if i%2 else Color("d6c9b1"),STONE)
	box(Vector3(0,1.844,0),Vector3(.325,.06,.326),SLATE,STONE)
	soft(Vector3(0,1.91,0),Vector3(.386,.085,.386),.016,LIME,STONE,Basis.IDENTITY,.013)
	soft(Vector3(0,1.965,0),Vector3(.325,.038,.325),.015,SLATE,STONE)
	for side in [-1,1]:
		box(Vector3(0,1.56,.158*side),Vector3(.154,.305,.018),IRON)
		for y in [1.44,1.68]:
			box(Vector3(0,y,.17*side),Vector3(.112,.013,.01),OLD_GOLD,METAL)
		for x in [-.024,.024]:
			box(Vector3(x,1.56,.172*side),Vector3(.015,.143,.01),OLD_GOLD,METAL)

func medallion():
	# Double-faced enamel with an inlaid locust branch.
	var face=Basis(Vector3.RIGHT,PI*.5)
	for side in [-1,1]:
		pose=Transform3D(Basis(Vector3.UP,0. if side==1 else PI),Vector3(0,1.16,0))
		turn(Vector3.ZERO,[Vector2(0,.013),Vector2(.19,.013),Vector2(.19,.032),Vector2(0,.032)],IRON,PAINT,28,face)
		turn(Vector3.ZERO,[Vector2(.182,.032),Vector2(.177,.04),Vector2(.165,.04),Vector2(.16,.032)],OLD_GOLD,METAL,28,face)
		rod(Vector3(-.021,-.119,.036),Vector3(.016,.099,.036),.006,OLD_GOLD)
		for j in 7:
			var sign_x=1 if j%2==0 else -1
			var origin=Vector3(-.015+j*.005,-.081+.029*j,.039)
			var delta=Vector3(.087*sign_x,.043,0) if j<6 else Vector3(.007,.044,0)
			var cross=Vector3(-delta.y,delta.x,0).normalized()*(.02 if j<6 else .014)
			for i in 2:
				rod(origin,origin+delta*.51+cross*(2*i-1)*.43,.009,OLD_GOLD,METAL,5)
				rod(origin+delta*.51+cross*(2*i-1)*.43,origin+delta,.009,OLD_GOLD,METAL,5)
	pose=Transform3D.IDENTITY

func lantern():
	turn(Vector3.ZERO,[Vector2(.126,1.984),Vector2(.126,2.01),Vector2(.086,2.045)],IRON,PAINT,8)
	turn(Vector3.ZERO,[Vector2(.086,2.044),Vector2(.117,2.296)],IVORY,LAMP,8)
	for i in 8:
		var out=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/8.)
		rod(out*.087+Vector3.UP*2.038,out*.119+Vector3.UP*2.297,.009,IRON,PAINT,6)
	turn(Vector3.ZERO,[Vector2(0,2.29),Vector2(.169,2.29),Vector2(.169,2.309),Vector2(.04,2.381),Vector2(0,2.394)],IRON,PAINT,8)
	turn(Vector3.ZERO,[Vector2(.027,2.38),Vector2(.024,2.405),Vector2(0,2.43)],OLD_GOLD,METAL,8)
