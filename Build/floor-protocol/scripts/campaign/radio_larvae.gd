extends "res://scripts/campaign/guest_stage.gd"
## A listening array hatches from the tile joints. The scene does not read
## microphones or chat. The last real step in this room attracts every bell.
const Wash=preload("res://scripts/campaign/swallow_room.gd")
const INK=Color("1c1417")
const BRASS=Color("bc8443")
const PLACEMENT=[
	Vector4(.89,1.834,0.,1.27),Vector4(1.14,2.35,0.,1.54),
	Vector4(.47,2.461,0.,.81),Vector4(1.25,1.89,0.,.65),
	Vector4(1.817,2.657,0.,1.23),Vector4(.66,1.989,0.,.66),
	Vector4(.57,2.189,1.,1.07),Vector4(.381,1.626,1.,.91),
	Vector4(1.041,1.852,1.,1.48),Vector4(1.641,2.557,1.,1.05),
	Vector4(1.998,1.929,1.,.82),Vector4(.918,2.64,1.,.67),
	Vector4(.718,2.211,2.,1.57),Vector4(1.238,1.838,2.,.77),
	Vector4(1.574,2.526,2.,1.31),Vector4(1.703,1.53,2.,.91),
	Vector4(.384,1.413,3.,1.07),Vector4(.596,2.245,3.,1.26)
]
const VOLUME=AABB(Vector3(.014,-.15,.014),Vector3(Wash.WIDTH-.028,3.24,Wash.DEPTH-.028))
var footsteps={}
var still=0.
var ended=false
var previous=0.
var horns=[]
var net
var warm
var relay=0
var heard=false
var last=-1.

static func active(f) -> bool:
	return f.world.has("refuge_radio") and not f.done.has("correction")

static func corner(row) -> Transform3D:
	var at=Vector3(0,row.y,0)
	var side=int(row.z)
	match side:
		0: at+=Vector3.RIGHT*row.x
		1: at+=Vector3(Wash.WIDTH,0,row.x)
		2: at+=Vector3(Wash.WIDTH-row.x,0,Wash.DEPTH)
		3: at+=Vector3(0,0,Wash.DEPTH-row.x)
	return Transform3D(Basis(Vector3.UP,-side*PI*.5),at)

func tick(w,dt: float):
	if ended: return
	var c=w.c
	var f=c.model.data.five_day
	var now=float(f.event_seconds)
	var room=w.refuge_radio.washroom
	if not is_instance_valid(room): return
	if f.correction_published or f.done.has("radio"):
		if shared.is_empty(): ended=true
		elif shared.silenced<0.: shared.silenced=now
		elif now-shared.silenced>1.28:
			ended=true
			shared={}
		return
	previous-=dt
	if previous>0.: return
	previous=.088
	var listening=false
	var loudest=.058
	var who=0
	var inside={}
	for p in c.game.players.values():
		if not Items.live(p): continue
		var at=room.to_local(p.global_position)
		if not VOLUME.has_point(at): continue
		at.y=0.
		var key=p.get_instance_id()
		var moved=at.distance_to(footsteps.get(key,at))
		inside[key]=at
		if shared.is_empty():
			shared={"at":now,"look":p.peer_id,"strike":-1.,"silenced":-1.,"answer":-1.}
		if moved>loudest and moved<2. and not p.crouching:
			loudest=moved
			who=p.peer_id
		# The room listens for a step and its absence. The person who
		# hears the answer need not be looking at a particular speaker.
		if present_body(p) and not p.focus_blocked: listening=true
	footsteps=inside
	if shared.is_empty(): return
	if who>0:
		shared.look=who
		shared.strike=now
	if not listening or who>0 or shared.strike<0. or now-shared.at<3.22:
		still=0.
		return
	still+=.088
	if still>2.38 and shared.answer<0.:
		shared.answer=now
		remember(w,"earshot","撤离通知 · 反向广播","我走到哪边，哪边的喇叭先转头。大家站定，瓷砖里传来两短一长。它们在听。")

static func horn() -> Meshwork:
	var b=Meshwork.new()
	var tilt=Basis(Vector3.RIGHT,PI*.5)
	var base=Color("48514c")
	var brass=Color("b98242")
	b.turn(Vector3.ZERO,[Vector2(0,-.099),Vector2(.037,-.086),Vector2(.043,-.067),Vector2(.042,-.05),Vector2(.028,-.041)],base,b.METAL,20,tilt)
	b.turn(Vector3.ZERO,[Vector2(.025,-.049),Vector2(.036,-.021),Vector2(.066,.04),Vector2(.103,.068),Vector2(.126,.079),Vector2(.124,.087),Vector2(.122,.086),Vector2(.098,.074),Vector2(.061,.046),Vector2(.035,.004)],brass,b.METAL,36,tilt)
	b.turn(Vector3.ZERO,[Vector2(.039,.011),Vector2(.034,-.016),Vector2(0,-.016)],INK,b.GLAZE,19,tilt)
	b.turn(Vector3.ZERO,[Vector2(.124,.076),Vector2(.129,.082),Vector2(.128,.091),Vector2(.121,.09),Vector2(.119,.085)],Color("efc482"),b.METAL,38,tilt)
	for i in 12:
		var r=Basis(Vector3.BACK,i*PI/6.)
		b.sweep([r*Vector3(.034,0,-.023),r*Vector3(.065,.003,.039),r*Vector3(.093,.004,.06),r*Vector3(.122,.006,.078)],.0027,Color("794e34"),b.METAL,5)
	# Delicate hairs on the rim, with different lengths on each side.
	for i in 24:
		var r=Basis(Vector3.BACK,i*PI/12.)
		var span=.04+.043*absf(sin(i*23.74))
		b.sweep([r*Vector3(.12,0,.087),r*Vector3(.125,.002,.098),r*Vector3(.106,.016,.087+span*.69),r*Vector3(.088,.019,.084+span)],.00148,INK,b.GLAZE,4)
	return b

static func drum() -> Meshwork:
	var b=Meshwork.new()
	var tilt=Basis(Vector3.RIGHT,PI*.5)
	b.turn(Vector3.ZERO,[Vector2(.032,-.011),Vector2(.049,.022),Vector2(.047,.036),Vector2(.035,.041),Vector2(.021,.016),Vector2(.0,.011)],Color("732d27"),b.GLAZE,20,tilt)
	b.turn(Vector3.ZERO,[Vector2(.024,.017),Vector2(.02,.02),Vector2(.013,.036),Vector2(.0,.04)],Color("eed2a1"),b.GLAZE,13,tilt)
	for i in 4:
		b.rod(Vector3(-.016,.009*i-.014,.041),Vector3(.016,.009*i-.014,.041),.0019,INK,b.METAL,5)
	return b

func mount(w):
	var room=w.refuge_radio.washroom
	global_transform=room.global_transform
	var brass=prop(horn(),self,"ListeningHorn",9.)
	var moving=prop(drum(),self,"Diaphragm",9.)
	var spring=Meshwork.new()
	var path=PackedVector3Array()
	for j in 75:
		var p=j/74.
		path.append(Vector3(cos(p*TAU*8.),sin(p*TAU*8.),0)*.024+Vector3.BACK*p)
	spring.sweep(path,.0073,BRASS,spring.METAL,6)
	var stem=prop(spring,self,"Neck",9.)
	var wire=Meshwork.new()
	for i in PLACEMENT.size():
		var row=PLACEMENT[i]
		var frame=corner(row)
		var jaw=branch(self,Vector3.ZERO)
		jaw.transform=frame
		var skull=branch(jaw,Vector3.ZERO)
		var cup=brass if i==0 else brass.duplicate()
		var membrane=moving if i==0 else moving.duplicate()
		var neck=stem if i==0 else stem.duplicate()
		if i==0:
			cup.reparent(skull,false)
			membrane.reparent(skull,false)
			neck.reparent(jaw,false)
		else:
			skull.add_child(cup)
			skull.add_child(membrane)
			jaw.add_child(neck)
		neck.position.z=.025
		horns.append({"jaw":jaw,"skull":skull,"stem":neck,"skin":membrane})
		# Grow from a tile seam. Cables hug the wall and never cross the
		# controls on the real device or the bathroom entrance.
		var foot=frame*Vector3(0,0,.026)
		var track=frame*Vector3(.12*sin(i*4.1),.17,.032)
		var bend=frame*Vector3(.08*cos(i*6.3),2.723-row.y,.03)
		wire.sweep([foot,track,.5*(track+bend)+frame.basis*Vector3(.047,.038,.008),bend],.006,INK,wire.GLAZE,6)
		wire.rod(foot-frame.basis.z*.016,foot+frame.basis.z*.024,.042,BRASS,wire.METAL,9)
	wire.sweep([Vector3(.015,2.72,2.88),Vector3(.022,2.723,.022),Vector3(2.061,2.72,.022),Vector3(2.065,2.721,2.864),Vector3(.024,2.717,2.866)],.013,INK,wire.GLAZE,8)
	net=prop(wire,self,"ListeningCircuit",9.)
	var kit=Fit.new()
	warm=kit.light(self,Vector3(.81,2.04,.83),Color("ffbf6d"),.36,2.56)
	kit.free()

func sample(w,s: Dictionary,dt: float):
	var c=w.c
	var viewer=to_local(eye(c.game.local_player))
	if not VOLUME.grow(.85).has_point(viewer):
		hide()
		return
	var p=c.game.players.get(int(s.look))
	var aim=to_local(eye(p)) if is_instance_valid(p) else Vector3.ONE
	if not VOLUME.grow(.18).has_point(aim): aim=Vector3(.98,1.12,1.29)
	var age=time-s.at
	var strike=time-s.strike if s.strike>=0. else 9.
	var cut=time-s.silenced if s.silenced>=0. else 0.
	var answer=time-s.answer if s.answer>=0. else -1.
	var level=1.-smoothstep(.0,.8,cut)
	var strength=1.-smoothstep(.5,2.88,strike)
	var beat=sin(time*27.)*.49+.5
	var responding=answer>=0. and answer<1.79
	if responding:
		strength=(1.-smoothstep(.0,.13,minf(absf(answer-.08),absf(answer-.27))))+.85*(smoothstep(.86,.96,answer)-smoothstep(1.21,1.53,answer))
	for i in horns.size():
		var bell=horns[i]
		var start=age-.39-.169*i
		var size=smoothstep(.0,.65,start)*PLACEMENT[i].w
		size*=1.-smoothstep(.0,.64,cut-.023*(17-i))
		bell.jaw.visible=size>.01
		if not bell.jaw.visible: continue
		var extension=(.096+.103*strength+.016*sin(time*3.14+i))*size
		bell.stem.scale=Vector3(size,size,extension)
		bell.skull.scale=Vector3.ONE*size
		bell.skull.position.z=extension+.077*size
		var d=bell.jaw.transform.affine_inverse()*aim-bell.skull.position
		var swivel=clampf(atan2(d.x,d.z),-1.16,1.16)
		var drop=clampf(-atan2(d.y,Vector2(d.x,d.z).length()),-.93,.92)
		var answer_to=Vector3(drop+.089*sin(i+time*3.35)+.19*strength,swivel+.18*sin(i+time*2.),.075*strength*sin(i+time*7.8))
		bell.skull.rotation=bell.skull.rotation.lerp(answer_to,1.-exp(-dt*(4.7+11.4*strength)))
		bell.skin.position.z=(beat*.021+.006)*strength
	net.visible=age>.17 and cut<1.16
	warm.light_energy=(.31+.23*strength)*level
	# Keep the original announcement intelligible. Do not play over the
	# review / tuning panel, and limit the chain to three quiet contacts.
	var muted=c.panel.visible or c.paused
	if age>relay*.89+.4 and relay<3:
		if not muted and age<relay*.89+.91:
			c.game.sound.spatial("other_coil",horns[relay*5].jaw.global_position,-25)
		relay+=1
	if s.answer>=0. and not heard:
		heard=true
		if not muted and answer<.4: c.game.sound.spatial("other_listen",horns[0].jaw.global_position,-22)
	if s.silenced>=0. and last<0.:
		last=time
		if not muted and cut<.32: c.game.sound.spatial("other_coil",horns[10].jaw.global_position,-23)
