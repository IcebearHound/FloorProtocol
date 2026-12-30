extends RefCounted
## The eighteen perimeter blocks have either a square plan or a return.
## Keep them instanced in the map: one opaque skin and one small kit per
## block, with no extra collision, transparent pass, or room light.
const WALL=preload("res://shaders/tenement.gdshader")
const IRON=preload("res://shaders/tenement_fittings.gdshader")
const PLASTER=preload("res://assets/fieldwork/rain_limewash.png")
const TIN=preload("res://assets/fieldwork/old_zinc.png")
const Courts=preload("res://scripts/campaign/walkup_shell.gd")
const WEAVE=preload("res://assets/fieldwork/veranda_weave.png")
const PAINT=["c3bc9e","aeaa99","949993","c8bfaa","c1b496","babcb3"]
const SKIRT=["6b7871","885746","596d75","777260","6b463a","465d64"]
const SILL=Color("a29b88")
const RUST=Color("624937")
const STEEL=Color("404341")
const IVORY=Color("cec5a9")
const SLATE=Color("5a716f")
var kit: BoxMesh
var seed_value: int
var poses: Array[Transform3D]=[]
var tints: PackedColorArray
var detail: PackedColorArray
var against=Vector3.ZERO
var plane=0.

func _init():
	var enamel=ShaderMaterial.new()
	enamel.shader=IRON
	enamel.set_shader_parameter("zinc",TIN)
	enamel.set_shader_parameter("weave",WEAVE)
	kit=BoxMesh.new()
	kit.material=enamel

func fit(facade: MeshInstance3D,number: int):
	if facade.has_node("RainGoods"): return
	var material=facade.get_active_material(0) as BaseMaterial3D
	if not material or not material.albedo_texture: return
	var height=roundf(facade.mesh.get_aabb().size.y)
	var elbow=str(facade.name).begins_with("flat_Lshape")
	var coat=ShaderMaterial.new()
	coat.shader=WALL
	coat.set_shader_parameter("atlas",material.albedo_texture)
	coat.set_shader_parameter("lime",PLASTER)
	coat.set_shader_parameter("height",height)
	coat.set_shader_parameter("elbow",elbow)
	coat.set_shader_parameter("block",float(number))
	var kind=str(facade.name)
	var profile=1 if "brick" in kind else (2 if "vertical_stripes" in kind else 0)
	coat.set_shader_parameter("frontage",profile)
	coat.set_shader_parameter("residents",Courts.BRICK if profile==1 else Courts.TILE)
	coat.set_shader_parameter("weave",WEAVE)
	if profile==1:
		coat.set_shader_parameter("clay",load("res://assets/cast_detail/registry/clay.res"))
		coat.set_shader_parameter("pointing",load("res://assets/cast_detail/registry/mortar.res"))
	coat.set_shader_parameter("wash",Color(PAINT[number%PAINT.size()]))
	coat.set_shader_parameter("band",Color(SKIRT[number%SKIRT.size()]))
	facade.material_override=coat
	seed_value=number
	poses.clear()
	tints.clear()
	detail.clear()
	# Wall runs are start, finish, facing, centre of first bay. Inset
	# corners of an L have different offsets from the street frontage.
	if elbow:
		run(Vector3(0,0,0),9.,Vector3.FORWARD,1.5,6.,height)
		run(Vector3(9,0,-9),12.,Vector3.FORWARD,1.5,6.,height)
		run(Vector3(0,0,18),21.,Vector3.BACK,1.5,6.,height)
		run(Vector3(21,0,-9),27.,Vector3.RIGHT,1.5,6.,height)
		run(Vector3(0,0,0),18.,Vector3.LEFT,4.5,6.,height)
		run(Vector3(9,0,-9),9.,Vector3.LEFT,1.5,6.,height)
	else:
		run(Vector3.ZERO,17.,Vector3.LEFT,2.5,3.,height)
		run(Vector3(17,0,0),17.,Vector3.RIGHT,2.5,3.,height)
		run(Vector3.ZERO,17.,Vector3.FORWARD,8.5,17.,height)
		run(Vector3(0,0,17),17.,Vector3.BACK,8.5,17.,height)
	roof(height,elbow)
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.use_custom_data=true
	batch.mesh=kit
	batch.instance_count=poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
		batch.set_instance_color(i,tints[i])
		batch.set_instance_custom_data(i,detail[i])
	var goods=MultiMeshInstance3D.new()
	goods.name="RainGoods"
	goods.multimesh=batch
	goods.layers=facade.layers
	goods.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	goods.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	goods.visibility_range_end=facade.visibility_range_end
	goods.visibility_range_end_margin=facade.visibility_range_end_margin
	facade.add_child(goods)
	if number==18 and str(facade.name)=="flat_square_concrete": service_lane(facade)

func box(center: Vector3,size: Vector3,paint: Color,style:=0):
	poses.append(Transform3D(Basis.from_scale(size),center))
	tints.append(paint)
	# Encode the wall normal and stand-off in the existing instance
	# stream. The kit folds back against the wall per view, not per tick.
	detail.append(Color(.25*style,.5+.5*against.x,.5+.5*against.z,(center.dot(against)-plane)/1.2))

func run(start: Vector3,width: float,outside: Vector3,first: float,step_m: float,top: float):
	var along=Vector3.RIGHT if outside.z!=0. else Vector3.BACK
	var front=outside.abs()
	var middle=start+along*width*.5
	box(middle+Vector3.UP*top,along*(width+.24)+front*.37+Vector3.UP*.19,SILL)
	box(middle+Vector3.UP*(top-.25)+outside*.08,along*width+front*.19+Vector3.UP*.16,STEEL)
	against=outside
	plane=start.dot(outside)
	# No freestanding pieces at pedestrian height. Ends terminate in a
	# collector above the existing shop lintels.
	# On short L returns the last bay is only 1.5 m off the corner.
	# Keep the leader clear of its sill and the balcony end cheeks.
	var inset=3. if step_m==6. and fmod(width-first,step_m)<1.8 else .35
	var pipe=start+along*(width-inset)+outside*.084
	box(pipe+Vector3.UP*(top+3.7)*.5,front*.18+along*.16+Vector3.UP*(top-3.94),RUST)
	box(pipe+Vector3.UP*3.78,front*.28+along*.3+Vector3.UP*.42,STEEL)
	var bay=first
	while bay<width:
		# Continuous stacks, not a scatter of unrelated boxes. On square
		# plans they flank the entrance. Leave both short L returns intact,
		# including the reserved listening window at (16.5,10.38,-9).
		var slot=roundi((bay-first)/step_m)
		var choice=seed_value+roundi(outside.x+2.*outside.z)
		var gallery=(step_m==6. and width>=18. and slot%3==posmod(choice,3)) or (step_m==3. and slot==1+2*posmod(choice,2))
		for floor_no in range(1,roundi((top-1.)*.25)):
			var pos=start+along*bay+Vector3.UP*(floor_no*4.+1.27)
			box(pos+outside*.108,along*(2.28 if step_m==6. else 1.96)+front*.41+Vector3.UP*.14,SILL)
			# Adjacent bays at the one concave corner can take stools, not
			# two balconies occupying each other's washing line.
			if step_m==6. and absf(pos.x-9.)<1.6 and absf(pos.z)<1.6: continue
			var key=pos.x*9.1+pos.z*5.2+seed_value*18.13+floor_no*7.
			var r=posmod(int(round(key)),17)
			if gallery:
				laundry(pos,along,outside,r,floor_no)
				continue
			if r<6:
				var duct=pos+outside*.29+Vector3.DOWN*.48+along*(.28 if r<3 else -.25)
				box(duct,along*1.02+front*.60+Vector3.UP*.61,IVORY if r%2 else SILL,3)
				box(duct+Vector3.DOWN*.35,along*1.15+front*.72+Vector3.UP*.085,STEEL)
			if r in [6,9,10,12]:
				var shade=pos+Vector3.UP*2.27
				box(shade+outside*.32,along*2.17+front*.68+Vector3.UP*.12,SLATE if r!=9 else RUST)
				box(shade+outside*.642+Vector3.DOWN*.081,along*2.17+front*.084+Vector3.UP*.15,STEEL)
			if r in [2,4,8,13] and step_m>=6.:
				var ledge=pos+outside*.47
				box(ledge,along*2.5+front*1.+Vector3.UP*.17,SILL)
				box(ledge+outside*.45+Vector3.UP*.55,along*2.5+front*.095+Vector3.UP*.88,SLATE if r!=4 else RUST,2)
				box(ledge+outside*.45+Vector3.UP*1.02,along*2.56+front*.11+Vector3.UP*.08,STEEL)
				if r==4 or r==8:
					var cloth=Color("acc4c2") if r==4 else Color("ab7254")
					box(ledge+outside*.535+Vector3.UP*.66-along*.45,along*.77+front*.058+Vector3.UP*.86,cloth,1)
					box(ledge+outside*.45+Vector3.UP*1.08-along*.45,along*.77+front*.23+Vector3.UP*.075,cloth)
				for sign_value in [-1.,1.]:
					box(ledge+along*sign_value*1.19+Vector3.UP*.56,front*.94+along*.097+Vector3.UP*.94,SILL)
		bay+=step_m
	against=Vector3.ZERO
	plane=0.

func laundry(pos: Vector3,along: Vector3,outside: Vector3,r: int,level: int):
	var depth=outside.abs()
	var floor_at=pos-Vector3.UP*1.184
	var slab=floor_at+outside*.489
	var bow=slab+outside*.414
	var steel=IVORY if r>7 else STEEL
	box(slab,along*2.663+depth*1.034+Vector3.UP*.171,SILL)
	box(bow+Vector3.UP*.531,along*2.571+depth*.144+Vector3.UP*.918,SLATE if r%3 else RUST,2)
	box(bow+Vector3.UP*1.021,along*2.594+depth*.18+Vector3.UP*.083,IVORY)
	for s in [-1.,1.]:
		var post=along*1.228*s
		box(slab+post+Vector3.UP*.557,along*.119+depth*.954+Vector3.UP*.966,SILL)
		box(bow+post+Vector3.UP*2.246,along*.072+depth*.076+Vector3.UP*2.393,steel)
	box(bow+Vector3.UP*3.418,along*2.598+depth*.135+Vector3.UP*.121,steel)
	if r>=5:
		# Slender aluminium tracks. Don't put an opaque card across the
		# animated glass or duplicate its light on the projected frame.
		box(bow+Vector3.UP*2.873,along*2.469+depth*.049+Vector3.UP*.055,steel)
		for s in [-1.,1.]:
			box(bow+along*.593*s+Vector3.UP*2.215,along*.041+depth*.051+Vector3.UP*2.332,steel)
	if r in [0,3,6,10,16]:
		var x=.456 if (level+seed_value)%2==0 else -.456
		var quilt=Color("ab7254") if r==3 or r==10 else Color("93a7ac")
		var at=bow+along*x+outside*.162
		box(at+Vector3.UP*.781,along*1.119+depth*.048+Vector3.UP*.992,quilt,1)
		box(at+Vector3.UP*1.259,along*1.119+depth*.219+Vector3.UP*.071,quilt)
		box(bow+Vector3.UP*1.245+outside*.108,along*2.457+depth*.043+Vector3.UP*.046,IVORY)
		for s in [-1.,1.]:
			box(bow+along*1.205*s+outside*.066+Vector3.UP*1.245,along*.071+depth*.172+Vector3.UP*.054,steel)

func roof(height: float,elbow: bool):
	var origin=Vector3(13. if elbow else 6.,height,-5. if elbow and seed_value%2==0 else 5.+seed_value%5)
	var lift=2.18+.38*(seed_value%3)
	box(origin+Vector3.UP*(lift*.5-.46),Vector3(4.6,lift+1.,4.),SILL)
	box(origin+Vector3.UP*lift,Vector3(5.,.22,4.46),STEEL)
	var duct=origin+Vector3(1.,1.15,-2.06)
	box(duct,Vector3(1.25,.84,.15),STEEL)
	for i in 4: box(duct+Vector3(0,.24-i*.17,-.12),Vector3(1.28,.063,.18),SLATE)
	# Independent roof lines break up the repeated silhouette on the way
	# back from the parcel desk. The aerial stays attached to the hut.
	if seed_value%3:
		var foot=origin+Vector3(-1.33,lift,1.4)
		var mast=2.7+(seed_value%5)*.36
		box(foot+Vector3.UP*mast*.5,Vector3(.112,mast,.112),STEEL)
		var boom=foot+Vector3.UP*(mast-.24)
		box(boom,Vector3(2.34,.072,.072),STEEL)
		for i in 5:
			box(boom+Vector3(.98-i*.5,0,0),Vector3(.058,.052,1.4-i*.17),STEEL,4)
	if seed_value%4!=1:
		var stack=Vector3(2.6,height,12. if elbow else 14.)
		for i in 2+seed_value%2:
			var pipe=stack+Vector3(1.43*i,0,0)
			box(pipe+Vector3.UP*.21,Vector3(.72,1.88,.8),RUST)
			box(pipe+Vector3.UP*1.12,Vector3(.86,.16,.92),SILL)


# B01 faces one bare concrete end wall across the service lane. Its
# equipment sits inside the existing ledge, clear of the pavement.
func service_lane(facade: MeshInstance3D):
	var rig=preload("res://scripts/campaign/residential_mesh.gd").new()
	var brass=Color("d99242")
	var pipe=Color("8eae9f")
	var collar=Color("534737")
	for x in [1.24,8.73,15.98]:
		var rise=Vector3(x,0,-.066)
		var high=rise+Vector3.UP*4.1
		rig.rod(rise,high,.053,pipe)
		rig.rod(high-Vector3.UP*.084,high+Vector3.UP*.036,.065,collar)
		rig.rod(high-Vector3.UP*.023,high+Vector3(0,-.023,.066),.054,pipe)
		rig.rod(high+Vector3(0,-.023,.042),high+Vector3(0,-.023,.067),.104,collar)
		for h in [.19,.87,2.44,2.56,3.78]:
			var at=rise+Vector3.UP*h
			rig.rod(at-Vector3.UP*.03,at+Vector3.UP*.03,.063,collar)
			rig.box(at+Vector3.BACK*.047,Vector3(.212,.048,.046),RUST,rig.METAL)
	# A pair of feeder lines step around the discharge, on separate saddles.
	for j in 2:
		var height=2.94+.125*j
		var trunk=Vector3(5.8-.125*j,0,-.061)
		var inlet=Vector3(13.1+.125*j,0,-.061)
		rig.tube([trunk+Vector3.UP*1.29,trunk+Vector3.UP*(height-.096),trunk+Vector3(.096,height,0),inlet+Vector3(-.096,height,0),inlet+Vector3.UP*(height-.096),inlet+Vector3.UP*2.06],.022,brass)
		var tip=inlet+Vector3.UP*2.06
		rig.rod(tip-Vector3.UP*.022,tip+Vector3.UP*.07,.033,collar)
		rig.rod(tip,tip+Vector3.BACK*.061,.024,brass)
		rig.rod(tip+Vector3.BACK*.036,tip+Vector3.BACK*.061,.055,STEEL)
		for x in [6.15,7.28,8.18,9.07,10.23,11.22,12.56]:
			rig.box(Vector3(x,height,-.054),Vector3(.047,.077,.103),RUST,rig.METAL)
	# Cast junction box, hinge knuckles, inspection seam and four fasteners.
	var centre=Vector3(5.74,1.33,-.049)
	rig.box(centre,Vector3(.475,.56,.095),STEEL,rig.METAL)
	rig.box(centre+Vector3.FORWARD*.063,Vector3(.436,.525,.036),pipe,rig.METAL)
	for s in [-1.,1.]:
		rig.box(centre+Vector3(.221,.141*s,-.057),Vector3(.035,.091,.043),collar,rig.METAL)
		for d in [-1.,1.]:
			var pin=centre+Vector3(.177*d,.21*s,-.075)
			rig.rod(pin,pin+Vector3.FORWARD*.018,.01,collar,rig.METAL,6)
	for i in 6: rig.box(centre+Vector3(0,.059-i*.036,-.085),Vector3(.254,.017,.021),STEEL,rig.METAL)
	var face=QuadMesh.new()
	face.size=Vector2(.738,1.106)
	var louvres=StandardMaterial3D.new()
	louvres.albedo_texture=preload("res://assets/fieldwork/extractor.png")
	louvres.metallic=.26; louvres.roughness=.84
	face.material=louvres
	for loc in [Vector3(3.1,1.64,-.045),Vector3(11.19,1.82,-.045)]:
		rig.box(loc,Vector3(.766,1.146,.082),STEEL,rig.METAL)
		rig.box(loc+Vector3(0,.594,-.021),Vector3(.846,.048,.134),pipe,rig.METAL)
		var grille=MeshInstance3D.new()
		grille.mesh=face; grille.position=loc+Vector3.FORWARD*.042; grille.rotation.y=PI
		grille.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grille.layers=facade.layers; grille.visibility_range_end=38.
		grille.set_meta("optical_only",true)
		facade.add_child(grille)
	var pipes=rig.mount(facade,"Discharge",facade.layers,38.)
	pipes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pipes.set_meta("optical_only",true)
	var paint=pipes.get_active_material(0)
	paint.metallic=.42; paint.roughness=.65
	paint.albedo_texture=TIN; paint.albedo_color=Color(1.82,1.97,1.88)
	paint.uv1_triplanar=true; paint.uv1_scale=Vector3.ONE*1.3
