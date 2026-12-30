extends Node3D
## A bridge remains under the residents' feet throughout. Everything else,
## including the direction of gravity, belongs to the local witness.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const Scenery=preload("res://scripts/campaign/seventh_scenery.gd")
const Witness=preload("res://scripts/campaign/seventh_witness.gd")
const WOOD=preload("res://shaders/seventh_distance.gdshader")
const SKY=preload("res://shaders/seventh_sky.gdshader")
const FLOOD=preload("res://shaders/seventh_tide.gdshader")
const CRASH={
	2:preload("res://assets/seventh_rites/kowtow.ogg"),
	3:preload("res://assets/seventh_rites/soundings.ogg"),
	4:preload("res://assets/seventh_rites/flytower.ogg")}
var night: int
var wood: ShaderMaterial
var sky: ShaderMaterial
var water: MeshInstance3D
var witness=Witness.new()
var panels: Array[MeshInstance3D]=[]
var rows: Array[MultiMeshInstance3D]=[]
var shaft: Array[MultiMeshInstance3D]=[]
var hands: Array[MeshInstance3D]=[]
var overhead: MeshInstance3D
var sedan: MeshInstance3D
var spillway: MultiMeshInstance3D
var sparks: MultiMeshInstance3D
var collapse: AudioStreamPlayer3D
var opening=0.
var opened=false
var sounded=false
var departing=false
var return_run=0.
var shock=0.
var pall=0.
var drowned=0.
var loose=0.
var bow=0.
var watched=false
var last_split=Vector2(-1.,-1.)

func install(stage):
	name="BeyondTheBalustrade"
	stage.add_child(self)
	night=stage.night
	wood=paint(WOOD)
	sky=paint(SKY)
	stage.pending.append(enclose)
	stage.pending.append(shutters)
	stage.pending.append(witness.fit.bind(self))
	match night:
		2:
			stage.pending.append(wedding)
			stage.pending.append(canopy)
		3:
			stage.pending.append(river)
			stage.pending.append(procession)
		4:
			stage.pending.append(circle)
			stage.pending.append(strings)
	stage.pending.append(confetti)

func paint(shader: Shader) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("anchor",global_position)
	mat.set_shader_parameter("night",night)
	return mat

func hang(n: GeometryInstance3D,key: String,mat: ShaderMaterial):
	n.name=key
	n.material_override=mat
	n.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("optical_only",true)
	# Geometry may extend above ground before its projection into the
	# isolated volume. Do not cull it using the district's street occluders.
	n.ignore_occlusion_culling=true
	add_child(n)

func piece(key: String,mesh: Mesh,mat: ShaderMaterial) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.mesh=mesh
	hang(n,key,mat)
	return n

func repeat_mesh(key: String,mesh: Mesh,poses: Array,wind=false) -> MultiMeshInstance3D:
	var copies=MultiMesh.new()
	copies.transform_format=MultiMesh.TRANSFORM_3D
	copies.use_custom_data=wind
	copies.mesh=mesh
	copies.instance_count=poses.size()
	for i in poses.size():
		copies.set_instance_transform(i,poses[i])
		if wind: copies.set_instance_custom_data(i,Color(fposmod(.7231*i,1.),fposmod(.4173*i,1.),fposmod(.8199*i,1.)))
	var n=MultiMeshInstance3D.new()
	n.multimesh=copies
	hang(n,key,wood)
	if wind: n.extra_cull_margin=26.
	return n

func enclose():
	var vault=BoxMesh.new()
	vault.size=Vector3(34.,22.,53.)
	sky.set_shader_parameter("plaster",preload("res://assets/fieldwork/rain_limewash.png"))
	var box=piece("UnderTheStreet",vault,sky)
	box.position=Vector3(0.,-3.56,1.5)
	collapse=AudioStreamPlayer3D.new()
	collapse.name="MovingArchitecture"
	collapse.stream=CRASH[night]
	collapse.bus="SFX"
	collapse.unit_size=6.
	collapse.max_distance=32.
	collapse.max_db=-8.
	collapse.volume_db=-12. if night!=4 else -9.
	add_child(collapse)

func shutters():
	var leaf=Scenery.new()
	leaf.shutter(night)
	var mesh=leaf.bake()
	for i in Rite.BAYS*2: panels.append(piece("SplitCeiling",mesh,wood))
	split()

func split():
	var pose=Vector2(opening,loose)
	if pose==last_split: return
	last_split=pose
	for i in panels.size():
		var n=panels[i]
		var side=-1. if i%2==0 else 1.
		var k=floori(i*.5)
		var z=Rite.GATE-(k+.5)*Rite.BAY
		var delay=(Rite.BAYS-1-k)*.064
		var u=smoothstep(delay,delay+.59,opening)
		var pos=Vector3(side*1.695,0.,z)
		var rot=Basis(Vector3.UP,-side*PI*.5)
		match night:
			2:
				# Each half of the bridal sedan becomes a wing.
				rot*=Basis(Vector3.RIGHT,-1.12*u)
				pos+=Vector3(side*5.6*u,(7.+k*.71)*u,0.)
			3:
				# Peel the soffits clear before they plunge under the water.
				pos.x+=side*4.5*smoothstep(.0,.58,u)
				pos.y-=smoothstep(.27,1.,u)*(6.+k*.71+26.*drowned)
				rot*=Basis(Vector3.RIGHT,-.48*u)
			4:
				rot*=Basis(Vector3.RIGHT,-u*(1.47+.126*k))
				pos+=Vector3(side*(6.+.447*k)*u,2.9*u,0.)
				var turn=Basis(Vector3.BACK,(k-3.)*.41*u+loose*PI)
				pos=Vector3.UP*1.58+turn*(pos-Vector3.UP*1.58)
				rot=turn*rot
		n.transform=Transform3D(rot,pos)

func wedding():
	# Fourteen tiered timber houses, each on a separate hinge. The floors
	# extend down as far as they extend up; both streets face the bridge.
	var model=Scenery.new()
	model.balcony(false)
	var balcony=model.bake()
	var levels=[]
	for j in range(-7,9):
		levels.append(Transform3D(Basis.IDENTITY,Vector3(0.,j*3.46,0.)))
	for i in 14:
		rows.append(repeat_mesh("Courtyard",balcony,levels))
	tip(0.)

func canopy():
	var chair=Scenery.new()
	chair.sedan()
	sedan=piece("Uncarried",chair.bake(),wood)
	var ribbon=Scenery.new()
	for i in 14:
		var s=-1. if i%2==0 else 1.
		var k=floori(i*.5)
		var z=Rite.GATE-(k+.5)*Rite.BAY
		var a=Vector3(10.2*s,13.5+sin(k*1.98)*2.3,z)
		var b=Vector3(.61*s,7.46+1.99*sin(k*.84),z-.83)
		ribbon.strip(a,b,Vector3.BACK*(.62+.16*sin(k*3.)),Vector3.DOWN*2.48,Scenery.RED)
		ribbon.strip(a+Vector3.UP*2.1,a+Vector3(-2.35*s,-23.1,.5),Vector3.BACK*.79,Vector3.LEFT*s*2.1,Scenery.LACQUER,36,true)
	overhead=piece("BridalSilk",ribbon.bake(),wood)
	var lamp=Scenery.new()
	lamp.festival_lamp()
	var lights=[]
	for i in 210:
		var s=-1. if i%2==0 else 1.
		var at=Vector3(s*(3.38+4.94*fposmod(.763*i,1.)),sin(1.437*i)*11.6+cos(.633*i)*4.83,21.-fposmod(.3921*i,1.)*40.)
		var size=.65+fposmod(i*.799,1.)
		lights.append(Transform3D(Basis(Vector3.BACK,.14*cos(3.7*i)).scaled(Vector3.ONE*size),at))
	sparks=repeat_mesh("SkyLanterns",lamp.bake(),lights)

func tip(t: float):
	for i in rows.size():
		var side=-1. if i%2==0 else 1.
		var k=floori(i*.5)
		var wave=.5+.5*cos(k*.87+t*.82)
		var lean=(.059*wave+.383*bow+.14*pall)*side
		var turn=Basis(Vector3.BACK,lean)*Basis(Vector3.UP,-side*PI*.5)
		var at=Vector3(side*(13.8-3.1*opening),-12.5+2.48*k+9.8*opening-6.82*bow+wave,-14.2+k*4.95)
		rows[i].transform=Transform3D(turn,at)
	if overhead:
		overhead.position.y=.21*sin(t*.81)-1.55*bow+4.5*pall
		sparks.position.y=.75*sin(t*.68)-5.6*bow+9.3*pall
		sparks.rotation.z=.11*sin(t*.41)

func river():
	wood.set_shader_parameter("banks",Vector2(Rite.MOUTH,Rite.GATE-Rite.PIER_BAYS*Rite.BAY))
	var boards=Scenery.new()
	boards.spillway()
	var deck=[]
	for i in range(Rite.PIER_BAYS*Rite.SLATS,Rite.BAYS*Rite.SLATS):
		deck.append(Transform3D(Basis.IDENTITY,Vector3.BACK*(Rite.GATE-(i+.5)*Rite.BOARD)))
	spillway=repeat_mesh("DropLeaves",boards.bake(),deck)
	spillway.extra_cull_margin=1.
	var post=Scenery.new()
	post.stilts()
	var supports=[]
	for i in Rite.TIERS:
		for j in Rite.BAYS+1:
			supports.append(Transform3D(Basis.IDENTITY,Vector3(0.,-Rite.STOREY*i,Rite.GATE-j*Rite.BAY)))
	repeat_mesh("TideMarks",post.bake(),supports)
	var sheet=PlaneMesh.new()
	sheet.size=Vector2(126.,126.)
	sheet.subdivide_width=64; sheet.subdivide_depth=64
	var mat=paint(FLOOD)
	mat.set_shader_parameter("face",Witness.PRINTS[3])
	water=piece("BlackRiver",sheet,mat)
	water.position.y=-.19

func procession():
	var barge=Scenery.new()
	barge.litter()
	var vessel=barge.bake()
	# The bottom five processions are initially underwater.
	for i in Rite.TIERS:
		var boats=[]
		for k in 8:
			for s in [-1.,1.]:
				var pos=Vector3(s*(5.29+3.6*fposmod(k*.392+i*.714,1.)),.27*sin(k*2.3+i),-16.8+k*5.41)
				boats.append(Transform3D(Basis(Vector3.UP,s*.21*cos(k*5.73)),pos))
		rows.append(repeat_mesh("SilentPallbearers",vessel,boats))
	var banner=Scenery.new()
	banner.streamer()
	var banners=[]
	for i in 38:
		var side=-1. if i%2==0 else 1.
		var pos=Vector3(side*(11.7+5.2*sin(i*1.18)),-2.31+2.94*sin(i*.53),-21.+floori(i*.5)*2.51)
		banners.append(Transform3D(Basis(Vector3.UP,-side*1.214).rotated(Vector3.BACK,.12*sin(i*1.264)),pos))
	sparks=repeat_mesh("SpiritBanners",banner.bake(),banners)
	tide(0.)

func tide(t: float):
	water.position.y=-.172+.032*sin(t*2.19)-Rite.EBB*drowned
	wood.set_shader_parameter("waterline",water.position.y)
	sparks.position.y=1.47*sin(t*.47)-6.2*drowned
	for i in rows.size():
		var barge=rows[i]
		barge.position=Vector3(.32*sin(t*.57+i),-.38-Rite.STOREY*i+.12*sin(t*1.19+i*.54)+1.13*drowned,2.48*sin(.36*t+i*1.27)+6.1*drowned)
		barge.rotation.z=.019*cos(.81*t+i)+.17*drowned*sin(i*1.62)
		barge.visible=barge.position.y+4.9>water.position.y

func circle():
	# Two audiences per drum, back to back. The one facing the threshold
	# sees the arrival; it is the other one that rises on the cut.
	var model=Scenery.new()
	model.balcony(true)
	var boxes=model.bake()
	var places=[]
	for j in 16:
		var rot=Basis(Vector3.BACK,TAU*j/16.)
		var at=rot*Vector3.DOWN*13.36
		for side in [-1.,1.]:
			var seat=rot if side>0. else rot*Basis(Vector3.UP,PI)
			places.append(Transform3D(seat,at+Vector3.BACK*1.051*side))
	for i in 8:
		rows.append(repeat_mesh("RevolvingBoxes",boxes,places))
	# Beyond the silk, four more rings share the very same seating plan.
	# The furthest balcony is still visible from the knot when it tears.
	for i in 4:
		var reverse=MultiMeshInstance3D.new()
		reverse.multimesh=rows[0].multimesh
		hang(reverse,"BelowTheStage",wood)
		shaft.append(reverse)
	roll(0.)

func strings():
	var puppet=Scenery.new()
	puppet.sleeve()
	var fingers=puppet.bake()
	for i in 6:
		var hand=piece("Marionettist",fingers,wood)
		hand.extra_cull_margin=12.
		hands.append(hand)
	var web=Scenery.new()
	for i in 48:
		var s=-1. if i%2==0 else 1.
		var root=Vector3(s*(3.22+.47*sin(1.82*i)),-4.2,-11.67+.549*i)
		var end=root+Vector3(s*(2.33+cos(i*2.21)),22.,4.48*sin(4.7*i))
		web.rod(root,end,.017 if i%5 else .044,Scenery.RED,Scenery.ENAMEL,4)
	overhead=piece("Rigging",web.bake(),wood)
	roll(0.)

func roll(t: float):
	for i in shaft.size():
		var ring=shaft[i]
		var turn=1. if i%2==0 else -1.
		var drop=smoothstep(.04*i,.58+.11*i,loose)
		ring.position=Vector3(0.,1.62,-37.7-i*6.3+21.6*drop)
		ring.rotation.z=i*.214+turn*(.075*t+PI*drop)
		ring.scale=Vector3.ONE*lerpf(1.22,.61+.035*i,drop)
	for i in rows.size():
		var turn=1. if i%2==0 else -1.
		var move=smoothstep(.05*i,.61+.05*i,loose)
		var drum=rows[i]
		drum.position=Vector3(0.,1.63,-11.93+4.12*i+3.2*move)
		drum.rotation.z=.236*i+turn*(.21*sin(.47*t+i)*(1.-bow)+1.17*opening+.61*bow+PI*move)
		drum.scale=Vector3(1.,1.,.88)*lerpf(1.04,.56+.062*i,move)
	for i in hands.size():
		var s=-1. if i%2==0 else 1.
		var k=floori(i*.5)
		var fold=smoothstep(k*.16,.61+k*.16,loose)
		var hand=hands[i]
		hand.position=Vector3(s*(5.61-.48*bow+1.23*fold),8.71-2.94*bow+sin(t*.91+i)*.26-5.82*fold,-7.4+k*9.44)
		hand.rotation=Vector3(-.17+.31*fold,-s*.31,-s*(.263+.04*cos(t+i)+fold*.29))
	if overhead:
		overhead.position.y=23.*loose
		overhead.visible=loose<1.

func confetti():
	var paper=Scenery.new()
	paper.scraps(night)
	var pieces=[]
	for i in 364:
		var s=-1. if i%2==0 else 1.
		var at=Vector3(s*(2.31+7.7*fposmod(i*.3863,1.)),0.,-15.+33.*fposmod(i*.17013,1.))
		var rot=Basis(Vector3.UP,1.61*i).rotated(Vector3.BACK,i*.271)
		pieces.append(Transform3D(rot.scaled(Vector3.ONE*(.31+.69*fposmod(.38*i,1.))),at))
	repeat_mesh("Unpaid",paper.bake(),pieces,true)

func suspend(away: bool):
	if not collapse: return
	if away: collapse.stop()
	else: collapse.stream_paused=true

func strike(stage,at: Vector3):
	sounded=true
	collapse.position=at+{2:Vector3(-1.4,2.5,-3.),3:Vector3(.5,-1.6,1.9),4:Vector3(.3,2.4,-2.1)}[night]
	if stage.sound is Node: collapse.play()

func perform(stage,eye: Camera3D,at: Vector3,dt: float,resume: bool):
	var t=stage.time
	var age=stage.since
	var given=stage.beat>=Rite.ANSWER
	var released=stage.beat==Rite.RELEASED
	var homeward=given if night==3 else released
	var look=-eye.global_basis.z
	if collapse.stream_paused: collapse.stream_paused=false
	if resume:
		opened=true; opening=1.
		sounded=night==2 or homeward
		watched=homeward
		witness.guest.hide()
		if homeward: return_run=1.
	if not opened and (Rite.START.z-at.z>.71 or t>2.64 or given):
		opened=true
		if night!=2: stage.cue("lung_joists" if night==3 else "strike_ratchet",at+Vector3(1.,2.61,-1.47),-13.)
	if opened: opening=minf(1.,opening+dt*.63)
	if not sounded and (opened if night==2 else homeward):
		strike(stage,at)
	if homeward:
		departing=departing or look.z>.15 or at.z>Rite.MOUTH
		if departing: return_run=maxf(return_run,smoothstep(-7.38,Rite.GATE-1.75,at.z))
	var rush=smoothstep(.03,.37,opening)*(1.-smoothstep(.48,.87,opening))
	var impact=smoothstep(.01,.19,age)*(1.-smoothstep(.26,.82,age))
	shock=maxf(rush,impact if homeward or stage.beat==Rite.CLAIM else 0.)
	match night:
		2:
			pall=smoothstep(.08,1.61,age) if released else 0.
			bow=smoothstep(.08,.93,age) if stage.beat==Rite.ANSWER else (1.-smoothstep(.0,.72,age) if stage.beat==Rite.CLAIM else 0.)
			tip(t)
		3:
			drowned=(1.-smoothstep(.03,1.09,age) if released else smoothstep(.04,2.43,age)) if given else 0.
			loose=drowned
			tide(t)
		4:
			bow=stage.wings.bow
			loose=smoothstep(.0,1.79,age) if released else 0.
			roll(t)
	split()
	for mat in [wood,sky]:
		mat.set_shader_parameter("seconds",t)
		mat.set_shader_parameter("opening",opening)
		mat.set_shader_parameter("shock",shock)
		mat.set_shader_parameter("pall",pall)
		mat.set_shader_parameter("loose",loose)
	wood.set_shader_parameter("drowned",drowned)
	witness.perform(self,stage,at,look,dt)
	if water:
		var mirror=water.material_override
		var pos=witness.idol.position
		mirror.set_shader_parameter("idol",Vector4(pos.x,pos.y,pos.z,witness.idol.scale.x))
		mirror.set_shader_parameter("seconds",t)
		mirror.set_shader_parameter("shock",shock)
		mirror.set_shader_parameter("drowned",drowned)
