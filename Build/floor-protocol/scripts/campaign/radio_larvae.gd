extends "res://scripts/campaign/guest_stage.gd"
## A listening array hatches from the tile joints. The scene does not read
## microphones or chat. The last real step in this room attracts every bell.
const Wash=preload("res://scripts/campaign/swallow_room.gd")
const Cast=preload("res://scripts/campaign/resonator_cast.gd")
const Batch=preload("res://scripts/campaign/fixture_batch.gd")
const BLOOM=preload("res://shaders/socket_bloom.gdshader")
const PLACEMENT=[
	Vector4(.89,1.834,0.,1.27),Vector4(1.14,2.35,0.,1.54),
	Vector4(.47,2.461,0.,.81),Vector4(1.25,1.89,0.,.65),
	Vector4(1.817,2.657,0.,1.23),Vector4(.66,1.989,0.,.66),
	Vector4(.57,2.189,1.,1.07),Vector4(.381,1.626,1.,.91),
	Vector4(1.041,1.852,1.,1.48),Vector4(1.641,2.557,1.,1.05),
	Vector4(1.998,1.929,1.,.82),Vector4(.918,2.64,1.,.67),
	Vector4(.718,2.211,2.,1.57),Vector4(1.238,1.838,2.,.77),
	Vector4(1.574,2.526,2.,1.31),Vector4(1.703,1.53,2.,.91),
	Vector4(.384,1.413,3.,1.07),Vector4(.396,2.245,3.,1.26)
]
const VOLUME=AABB(Vector3(.014,-.15,.014),Vector3(Wash.WIDTH-.028,3.24,Wash.DEPTH-.028))
var footsteps={}
var still=0.
var ended=false
var previous=0.
var horns=[]
var cups: MultiMesh
var drums: MultiMesh
var springs: MultiMesh
var bloom=ShaderMaterial.new()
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

func mount(w):
	var room=w.refuge_radio.washroom
	global_transform=room.global_transform
	var total=PLACEMENT.size()
	var bounds=VOLUME.grow(.37)
	cups=Batch.fit(self,"ListeningHorn",Cast.bell(),total,bounds,9.)
	drums=Batch.fit(self,"Diaphragm",Cast.drum(),total,bounds,9.)
	springs=Batch.fit(self,"Neck",Cast.flex(),total,bounds,9.)
	var patch=QuadMesh.new()
	patch.size=Vector2(.323,.493)
	bloom.shader=BLOOM
	bloom.set_shader_parameter("wash",preload("res://assets/fieldwork/rain_limewash.png"))
	patch.material=bloom
	var tiles=Batch.fit(self,"CrackedGlaze",patch,total,bounds,9.)
	var wire=Cast.new()
	for i in total:
		var row=PLACEMENT[i]
		var frame=corner(row)
		var jaw=branch(self,Vector3.ZERO)
		jaw.transform=frame
		horns.append({"jaw":jaw,"skull":branch(jaw,Vector3.ZERO),"local":frame.affine_inverse()})
		var pitch=[Wash.PITCH,Wash.DEPTH/14.,Wash.PITCH,.573/3.][int(row.z)]
		var line=snappedf(row.x,pitch)-row.x
		wire.socket(frame,Vector2(line,2.723-row.y))
		tiles.set_instance_transform(i,frame*Transform3D(Basis.IDENTITY,Vector3(0.,-.078,.021)))
	tiles.visible_instance_count=total
	var width=Wash.WIDTH-.03
	var depth=Wash.DEPTH-.03
	wire.sweep([Vector3(.03,2.723,depth),Vector3(.03,2.723,.03),Vector3(width,2.723,.03),
		Vector3(width,2.723,depth),Vector3(.03,2.723,depth)],.014,Cast.SHEATH,Cast.ZINC,10)
	net=prop(wire,self,"ListeningCircuit",9.)
	var kit=Fit.new()
	warm=kit.light(self,Vector3(.81,2.04,.83),Color("ffca87"),.36,2.56)
	warm.shadow_enabled=false
	warm.light_cull_mask=1
	kit.free()

# Use both ends of the joint. A vertically stretched spring used to miss
# its bearing as soon as the bell turned to look sideways.
func pose_bell(index: int,bell,size: float,beat: float):
	var swing: Transform3D=bell.skull.transform
	var at: Transform3D=bell.jaw.transform
	var rear=swing*Vector3(0.,0.,-.078)
	var seat=Vector3(0.,0.,.038)
	var run=rear-seat
	var x=Vector3.UP.cross(run).normalized()
	var y=run.normalized().cross(x)
	springs.set_instance_transform(index,at*Transform3D(Basis(x*size,y*size,run),seat))
	cups.set_instance_transform(index,at*swing)
	drums.set_instance_transform(index,at*swing*Transform3D(Basis.IDENTITY,Vector3.BACK*beat))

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
	var shown=0
	var follow=1.-exp(-dt*(4.7+11.4*strength))
	for i in horns.size():
		var bell=horns[i]
		var start=age-.39-.169*i
		var size=smoothstep(.0,.65,start)*PLACEMENT[i].w
		size*=1.-smoothstep(.0,.64,cut-.023*(horns.size()-1-i))
		bell.jaw.visible=size>.01
		if not bell.jaw.visible: continue
		var extension=(.096+.103*strength+.016*sin(time*3.14+i))*size
		bell.skull.scale=Vector3.ONE*size
		bell.skull.position.z=.038+extension+.078*size
		var d=bell.local*aim-bell.skull.position
		var swivel=clampf(atan2(d.x,d.z),-1.16,1.16)
		var drop=clampf(-atan2(d.y,Vector2(d.x,d.z).length()),-.93,.92)
		var answer_to=Vector3(drop+.089*sin(i+time*3.35)+.19*strength,swivel+.18*sin(i+time*2.),.075*strength*sin(i+time*7.8))
		bell.skull.rotation=bell.skull.rotation.lerp(answer_to,follow)
		pose_bell(shown,bell,size,(beat*.021+.006)*strength)
		shown+=1
	if shown!=cups.visible_instance_count:
		cups.visible_instance_count=shown
		drums.visible_instance_count=shown
		springs.visible_instance_count=shown
	bloom.set_shader_parameter("signal_level",Vector3(age,strength,cut))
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
