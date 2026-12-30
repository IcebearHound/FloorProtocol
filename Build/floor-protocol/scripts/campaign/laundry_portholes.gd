extends Node3D
## B04. The imported washer and dryer lids are individually hinged, even
## where the surrounding console and tub are a single four-machine mesh.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const FASCIA=preload("res://assets/fieldwork/twin_fascia.png")
const GLASS=preload("res://shaders/spin_glass.gdshader")
const ENAMEL=Color("d5d5c8")
const RUBBER=Color("293134")
const BROWN=Color("776358")
const STEEL=Color("babbb1")
const WASH="washer"
const DRY="dryer"
var followers=[]
var drive: ShaderMaterial
var swing: ShaderMaterial
var stations={}
var fronts=0
var covers=0

static func optical(node: GeometryInstance3D):
	node.set_meta("optical_only",true)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func spread(parent: Node3D,title: String,mesh: Mesh,places: Array):
	if places.is_empty(): return
	var batch=MultiMesh.new()
	batch.mesh=mesh
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.instance_count=places.size()
	for i in places.size(): batch.set_instance_transform(i,places[i])
	var member=MultiMeshInstance3D.new()
	member.name=title
	member.multimesh=batch
	optical(member)
	parent.add_child(member)

static func furnish(block: Node3D) -> MeshInstance3D:
	# Permanent trim belongs to the building, not to a task or avatar.
	# Never hide a collision, a pickup, the folding counter, or a drum.
	var existing=block.get_node_or_null("Washhouse")
	if existing: return existing
	var kit=MeshInstance3D.new()
	kit.name="Washhouse"
	kit.mesh=preload("res://assets/night_round/washhouse.res")
	kit.visibility_range_end=38.
	kit.visibility_range_end_margin=2.
	kit.layers=block.get_node("basket").layers
	kit.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	block.add_child(kit)
	for key in kit.mesh.get_meta("shells"):
		block.get_node(key).hide()
	return kit

func fit(panels: Dictionary):
	var block=panels.washer.parent
	furnish(block)
	var inverse=global_transform.affine_inverse()
	var banks={WASH:[],DRY:[]}
	var controls=[]
	for door in block.find_children("Laundry*","MeshInstance3D",true,false):
		var model=str(door.name)
		var big=model.begins_with("Laundry_S_conver")
		if not big and not model.begins_with("Laundry_cover"): continue
		var key=DRY if big else WASH
		var self_frame=frame(door,big)
		# A return to the store can happen with the lid already open. Use
		# its closed fixture for the console; the glass follows it live.
		var start=door.global_transform
		var live=door==panels[key].mesh
		if live: start=block.global_transform*panels[key].transform
		var center=inverse*start*self_frame
		if not big: controls.append(center)
		if live:
			stations[key]=center
			var driven=MeshInstance3D.new()
			driven.name="Glass04_"+key
			driven.mesh=porthole(big,true)
			driven.transform=inverse*door.global_transform*self_frame
			optical(driven)
			add_child(driven)
			followers.append([door,self_frame,driven])
		else:
			banks[key].append(center)
		covers+=1
	for key in banks: spread(self,"Bank_"+key,porthole(key==DRY,false),banks[key])
	spread(self,"Controls",console_mesh(),controls)
	fronts=controls.size()

static func frame(door: MeshInstance3D,big: bool) -> Transform3D:
	# Metres, from the centres of the prefab's two glass surfaces. The
	# exporter made the local X axis point outwards and scaled by 100.
	var socket=Vector3(.0177,-.462,-.0096) if big else Vector3(.005,-.378,.002)
	var axis=Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
	var by=door.global_transform.basis.get_scale().abs()
	return Transform3D(Basis.from_scale(Vector3.ONE/by)*axis,socket/by)

func socket() -> Transform3D:
	var normal=stations.washer.basis.z.normalized()
	var right=Vector3.UP.cross(normal).normalized()
	return Transform3D(Basis(right,normal.cross(right),normal),stations.washer.origin)

func tick(now: float,loaded: float,ready_at: float,strike: float,collected: bool,draw: float=-1.):
	var inverse=global_transform.affine_inverse()
	for row in followers: row[2].transform=inverse*row[0].global_transform*row[1]
	var travel=maxf(0.,now-loaded-1.14) if loaded>=0. else 0.
	var duration=maxf(0.,ready_at-loaded-1.14)
	# Follow the host's start and stop stamps. Leaving earshot, pausing
	# or watching a late snapshot cannot start a second local cycle.
	var t=clampf(travel/maxf(.001,duration),0.,1.)
	var pulse=sin(t*PI)
	drive.set_shader_parameter("full",loaded>=0. and (not collected or draw>=0.))
	swing.set_shader_parameter("full",not collected)
	drive.set_shader_parameter("spin",TAU*4.*smoothstep(.0,1.,t)-TAU*2.*smoothstep(.85,1.93,draw))
	drive.set_shader_parameter("torque",maxf(pulse*pulse,sin(PI*smoothstep(.83,1.9,draw))))
	var age=now-strike-.1
	swing.set_shader_parameter("torque",exp(-age*10.) if strike>=0. and age>=0. and age<.53 else 0.)

func console_mesh() -> ArrayMesh:
	var casting=Cast.new()
	var pivot=Vector3(0,.555,.009)
	casting.box(Vector3(0,.492,.002),Vector3(.822,.317,.012),ENAMEL,Cast.IRON)
	casting.box(pivot,Vector3(.808,.176,.008),STEEL,Cast.ZINC)
	casting.rod(pivot+Vector3(0,0,.005),pivot+Vector3(0,0,.014),.048,ENAMEL,Cast.ZINC,24)
	casting.turn(pivot,[Vector2(.038,.013),Vector2(.038,.035),Vector2(.033,.039),Vector2(0,.039)],Color.WHITE,Cast.RUBBER,24,Cast.FACE)
	casting.box(pivot+Vector3(.011,.016,.04),Vector3(.004,.025,.002),Color("ffd69d"),Cast.PAINT,Basis(Vector3.BACK,-.631))
	for i in 4:
		var button=pivot+Vector3(.166+.0436*i,-.027,.009)
		casting.box(button,Vector3(.035,.016,.009),RUBBER,Cast.PAINT)
	for side in [-1,1]:
		casting.box(Vector3(.337*side,.393,.012),Vector3(.054,.091,.011),STEEL,Cast.ZINC)
		casting.box(Vector3(.337*side,.392,.018),Vector3(.01,.041,.002),RUBBER,Cast.PAINT)
	casting.box(Vector3(0,.424,.01),Vector3(.323,.009,.01),STEEL,Cast.ZINC)
	var result=casting.bake()
	var dial=SurfaceTool.new()
	dial.begin(Mesh.PRIMITIVE_TRIANGLES)
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		dial.set_uv(Vector2(.003+.994*uv.x,.003+.494*uv.y))
		dial.set_normal(Vector3.BACK)
		dial.add_vertex(pivot+Vector3((uv.x-.5)*.79,(.5-uv.y)*.161,.005))
	for k in [0,1,2,2,3,0]: dial.add_index(k)
	var face=StandardMaterial3D.new()
	face.albedo_texture=FASCIA
	face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.roughness=.37
	dial.set_material(face)
	dial.commit(result)
	return result

func porthole(big: bool,live: bool) -> ArrayMesh:
	var shell=Cast.new()
	var radius=.437 if big else .309
	var center=Vector3(0,0,.018)
	shell.turn(center,[Vector2(radius*1.034,-.025),Vector2(radius*1.034,.018),Vector2(radius*.99,.029),Vector2(radius*.914,.029)],STEEL,Cast.ZINC,36,Cast.FACE)
	shell.turn(center,[Vector2(radius*.925,.026),Vector2(radius*.89,.032),Vector2(radius*.834,.037),Vector2(radius*.78,.028)],RUBBER,Cast.PAINT,36,Cast.FACE)
	shell.turn(center,[Vector2(radius*.813,.032),Vector2(radius*.80,.037),Vector2(radius*.759,.03)],Color.WHITE,Cast.ZINC,36,Cast.FACE)
	var sign=1. if big else -1.
	var lug=center+Vector3(radius*sign,.0,.03)
	shell.casting(lug,Vector3(.062,.172,.051),.011,Cast.ZINC)
	shell.casting(lug+Vector3(0,0,.026),Vector3(.046,.123,.017),.006,Cast.RUBBER)
	var result=shell.bake()
	var glass=SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.set_normal(Vector3.BACK); glass.set_uv(Vector2.ZERO)
	glass.add_vertex(center+Vector3.BACK*.059)
	const STEPS=36
	for i in STEPS:
		var u=Vector2.from_angle(i*TAU/STEPS)
		for ring in 3:
			var d=(ring+1)/3.
			glass.set_normal(Vector3(u.x*d*.34,u.y*d*.34,1).normalized())
			glass.set_uv(u*d)
			glass.add_vertex(center+Vector3(u.x*radius*.78*d,u.y*radius*.78*d,.059-.032*d*d))
		var k=1+3*i
		var l=1+3*((i+1)%STEPS)
		for j in [0,l,k,k,l,l+1,k,l+1,k+1,k+1,l+1,l+2,k+1,l+2,k+2]: glass.add_index(j)
	var m=ShaderMaterial.new()
	m.shader=GLASS
	m.set_shader_parameter("load_map",preload("res://assets/fieldwork/inside_spin.png"))
	m.set_shader_parameter("dew",preload("res://assets/fieldwork/dew_height.png"))
	m.set_shader_parameter("dryer",big)
	m.set_shader_parameter("bank",not live)
	if live:
		if big: swing=m
		else: drive=m
	glass.set_material(m)
	glass.commit(result)
	return result
